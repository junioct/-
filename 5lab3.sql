ФУНКЦИЯ (Расчет KPI специалиста)
DELIMITER //

CREATE FUNCTION GetAvgResolutionDays(p_spec_id VARCHAR(4)) 
RETURNS DECIMAL(5,2)
READS SQL DATA
BEGIN
    DECLARE v_avg_days DECIMAL(5,2);
   
    SELECT AVG(DATEDIFF(completion_date, reg_date)) INTO v_avg_days
    FROM Requests
    WHERE spec_id = p_spec_id AND status = 'Выполнена' AND completion_date IS NOT NULL;

    IF v_avg_days IS NULL THEN
        SET v_avg_days = 0;
    END IF;
    
    RETURN v_avg_days;
END //

DELIMITER ;
Вызов функции (покажет за сколько дней специалист справляется с заявкой):
SELECT GetAvgResolutionDays('2001') AS Avg_Days;

ПРОЦЕДУРА (Назначает заявку специалисту с наименьшим количеством активных заявок)

DELIMITER //
CREATE PROCEDURE AutoAssignSpecialist(IN p_req_id VARCHAR(6))
BEGIN
    DECLARE v_best_spec_id VARCHAR(4);
    
    SELECT s.spec_id INTO v_best_spec_id
    FROM Specialists s
    LEFT JOIN Requests r ON s.spec_id = r.spec_id AND r.status = 'В работе'
    GROUP BY s.spec_id
    ORDER BY COUNT(r.req_id) ASC
    LIMIT 1;
    
    UPDATE Requests 
    SET spec_id = v_best_spec_id, status = 'В работе'
    WHERE req_id = p_req_id;
END //

DELIMITER ;

Вызов процедуры:
CALL AutoAssignSpecialist('000004');

Результат:
SELECT * FROM Requests WHERE req_id = '000004';

ТРИГГЕР
CREATE TABLE SpecialistWorkload (
    spec_id VARCHAR(4) PRIMARY KEY,
    total_requests INT DEFAULT 0,
    FOREIGN KEY (spec_id) REFERENCES Specialists(spec_id)
);

INSERT INTO SpecialistWorkload (spec_id, total_requests)
SELECT spec_id, COUNT(req_id) FROM Requests WHERE spec_id IS NOT NULL GROUP BY spec_id;


НА ДОБАВЛЕНИЕ
DELIMITER //

CREATE TRIGGER trg_AddRequest
AFTER INSERT ON Requests
FOR EACH ROW
BEGIN
    IF NEW.spec_id IS NOT NULL THEN
        UPDATE SpecialistWorkload 
        SET total_requests = total_requests + 1 
        WHERE spec_id = NEW.spec_id;
    END IF;
END //

DELIMITER ;

НА УДАЛЕНИЕ
DELIMITER //

CREATE TRIGGER trg_DeleteRequest
AFTER DELETE ON Requests
FOR EACH ROW
BEGIN
    IF OLD.spec_id IS NOT NULL THEN
        UPDATE SpecialistWorkload 
        SET total_requests = total_requests - 1 
        WHERE spec_id = OLD.spec_id;
    END IF;
END //

DELIMITER ;
КУРСОР
CREATE TABLE Requests_Backup LIKE Requests;

DELIMITER //

CREATE PROCEDURE BackupRequests()
BEGIN
    DECLARE v_req_id VARCHAR(6);
    DECLARE v_reg_date DATE;
    DECLARE v_description TEXT;
    DECLARE v_status VARCHAR(50);
    DECLARE v_emp_id VARCHAR(4);
    DECLARE v_cat_id VARCHAR(2);
    DECLARE v_prior_id VARCHAR(2);
    DECLARE v_spec_id VARCHAR(4);
    DECLARE v_equip_id VARCHAR(6);
    DECLARE v_completion_date DATE;
    
    DECLARE v_done INT DEFAULT FALSE;
    
    DECLARE cur CURSOR FOR 
        SELECT req_id, reg_date, description, status, emp_id, cat_id, prior_id, spec_id, equip_id, completion_date 
        FROM Requests;
            DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = TRUE;

    OPEN cur;
    read_loop: LOOP
        FETCH cur INTO v_req_id, v_reg_date, v_description, v_status, v_emp_id, v_cat_id, v_prior_id, v_spec_id, v_equip_id, v_completion_date;
        
        IF v_done THEN
            LEAVE read_loop;
        END IF;
        
        INSERT INTO Requests_Backup 
        VALUES (v_req_id, v_reg_date, v_description, v_status, v_emp_id, v_cat_id, v_prior_id, v_spec_id, v_equip_id, v_completion_date);
        
    END LOOP;
    
    CLOSE cur;
END //

DELIMITER ;

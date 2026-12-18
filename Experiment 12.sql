-- Experiment 12: session variables, stored procedures, cursors and transactions.
-- Run the SQL blocks in sequence in one MySQL Workbench connection.
-- The CREATE PROCEDURE blocks are for first use only; if already created, skip them and run CALL.
-- Verify the practice precheck returns practice_rows = 0 before executing e12_practice.
-- Roll back the transaction immediately if any practice write fails.
-- The local students table lacks major; NULL is used for that unavailable field.

-- existing procedures
SELECT ROUTINE_SCHEMA,ROUTINE_NAME FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA IN ('score_lab','library_lab') AND ROUTINE_NAME LIKE 'e12_%';

-- students schema
SELECT COLUMN_NAME,COLUMN_TYPE FROM information_schema.COLUMNS WHERE TABLE_SCHEMA='score_lab' AND TABLE_NAME='students' ORDER BY ORDINAL_POSITION;

-- student init
USE score_lab;
SET @sid=1;
SET @name=NULL,@major=NULL;

-- student found
SELECT sname, NULL INTO @name,@major FROM students WHERE sid=@sid;
SELECT @sid AS sid,@name AS student_name,@major AS major;

-- student warning
SET @sid=999;
SELECT sname, NULL INTO @name,@major FROM students WHERE sid=@sid;
SHOW WARNINGS;

-- student stale
SELECT @sid AS requested_id,@name AS old_name,@major AS old_major;

-- student proc
DELIMITER //
CREATE PROCEDURE score_lab.e12_lookup(IN p_sid INT)
BEGIN
    DECLARE v_name VARCHAR(100);
    DECLARE v_major VARCHAR(40);
    DECLARE v_found BOOLEAN DEFAULT TRUE;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_found=FALSE;
    SELECT sname, NULL INTO v_name,v_major FROM students WHERE sid=p_sid;
    IF v_found THEN
        SELECT p_sid AS sid,v_name AS student_name,v_major AS major;
    ELSE
        SELECT p_sid AS sid,'Student not found' AS message;
    END IF;
END //
DELIMITER ;

-- student call1
CALL score_lab.e12_lookup(1);

-- student call999
CALL score_lab.e12_lookup(999);

-- course rows
SELECT sid,score FROM score_lab.scores WHERE cid=101 ORDER BY sid;

-- course proc
DELIMITER //
CREATE PROCEDURE score_lab.e12_course(IN p_cid INT)
BEGIN
    DECLARE done BOOLEAN DEFAULT FALSE;
    DECLARE grade DECIMAL(5,2);
    DECLARE n INT DEFAULT 0;
    DECLARE graded INT DEFAULT 0;
    DECLARE points DECIMAL(12,2) DEFAULT 0;
    DECLARE cur CURSOR FOR SELECT score FROM scores WHERE cid=p_cid ORDER BY sid;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET done=TRUE;
    OPEN cur;
    read_scores: LOOP
        FETCH cur INTO grade;
        IF done THEN LEAVE read_scores; END IF;
        SET n=n+1;
        IF grade IS NOT NULL THEN
            SET graded=graded+1;
            SET points=points+grade;
        END IF;
    END LOOP;
    CLOSE cur;
    SELECT p_cid AS cid,n AS fetched_rows,graded AS graded_rows,points AS total_points;
END //
DELIMITER ;

-- course101
CALL score_lab.e12_course(101);

-- course999
CALL score_lab.e12_course(999);

-- practice precheck
SELECT (SELECT COUNT(*) FROM score_lab.students WHERE sid=1) AS student_exists, (SELECT COUNT(*) FROM score_lab.scores WHERE cid=102) AS course_102_rows, (SELECT COUNT(*) FROM score_lab.scores WHERE sid=1 AND cid=102) AS practice_rows, (SELECT ENGINE FROM information_schema.TABLES WHERE TABLE_SCHEMA='score_lab' AND TABLE_NAME='scores') AS engine;

-- practice proc
DELIMITER //
CREATE PROCEDURE score_lab.e12_practice(IN p_grade DECIMAL(5,2))
BEGIN
    DECLARE added,changed,removed INT;
    DECLARE first_grade,last_grade DECIMAL(5,2);
    INSERT INTO scores(sid,cid,score) VALUES(1,102,p_grade);
    SET added=ROW_COUNT();
    SELECT score INTO first_grade FROM scores WHERE sid=1 AND cid=102;
    UPDATE scores SET score=88.00 WHERE sid=1 AND cid=102;
    SET changed=ROW_COUNT();
    SELECT score INTO last_grade FROM scores WHERE sid=1 AND cid=102;
    DELETE FROM scores WHERE sid=1 AND cid=102;
    SET removed=ROW_COUNT();
    SELECT added,first_grade,changed,last_grade,removed;
END //
DELIMITER ;

-- practice call
START TRANSACTION;
CALL score_lab.e12_practice(84.00);
ROLLBACK;

-- practice final
SELECT COUNT(*) AS practice_rows FROM score_lab.scores WHERE sid=1 AND cid=102;

-- book baseline
SELECT book_id,title,price,stock FROM library_lab.books ORDER BY book_id;

-- book vars
USE library_lab;
SET @book_id=102;
SET @title=NULL,@price=NULL,@stock=NULL;
SELECT title,price,stock INTO @title,@price,@stock FROM books WHERE book_id=@book_id;
SELECT @book_id AS book_id,@title AS title,@price AS price,@stock AS stock;

-- book lookup proc
DELIMITER //
CREATE PROCEDURE library_lab.e12_book_lookup(IN p_book_id INT)
BEGIN
    DECLARE v_title VARCHAR(150);
    DECLARE v_price DECIMAL(10,2);
    DECLARE v_stock INT;
    DECLARE v_found BOOLEAN DEFAULT TRUE;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_found=FALSE;
    SELECT title,price,stock INTO v_title,v_price,v_stock FROM books WHERE book_id=p_book_id;
    IF v_found THEN
        SELECT p_book_id AS book_id,v_title AS title,v_price AS price,v_stock AS stock;
    ELSE
        SELECT p_book_id AS book_id,'Book not found' AS message;
    END IF;
END //
DELIMITER ;

-- book found
CALL library_lab.e12_book_lookup(102);

-- book missing
CALL library_lab.e12_book_lookup(999);

-- stock cursor proc
DELIMITER //
CREATE PROCEDURE library_lab.e12_book_stock_total()
BEGIN
    DECLARE done BOOLEAN DEFAULT FALSE;
    DECLARE v_stock INT;
    DECLARE n INT DEFAULT 0;
    DECLARE copies BIGINT DEFAULT 0;
    DECLARE cur CURSOR FOR SELECT stock FROM books ORDER BY book_id;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET done=TRUE;
    OPEN cur;
    read_books: LOOP
        FETCH cur INTO v_stock;
        IF done THEN LEAVE read_books; END IF;
        SET n=n+1;
        SET copies=copies+v_stock;
    END LOOP;
    CLOSE cur;
    SELECT n AS titles,copies AS total_copies;
END //
DELIMITER ;

-- stock cursor call
CALL library_lab.e12_book_stock_total();

-- stock aggregate
SELECT COUNT(*) AS titles,SUM(stock) AS total_copies FROM library_lab.books;

-- stock change proc
DELIMITER //
CREATE PROCEDURE library_lab.e12_change_stock(IN p_book_id INT,IN p_delta INT)
BEGIN
    DECLARE affected INT;
    UPDATE books SET stock=stock+p_delta
    WHERE book_id=p_book_id AND stock+p_delta BETWEEN 0 AND 2147483647;
    SET affected=ROW_COUNT();
    SELECT p_book_id AS book_id,p_delta AS requested_change,affected AS affected_rows,
           (SELECT stock FROM books WHERE book_id=p_book_id) AS current_stock;
END //
DELIMITER ;

-- stock before
SELECT book_id,stock FROM library_lab.books WHERE book_id=102;

-- stock increase
START TRANSACTION;
CALL library_lab.e12_change_stock(102,3);

-- stock decrease
CALL library_lab.e12_change_stock(102,-20);

-- stock rollback
ROLLBACK;
SELECT book_id,stock FROM library_lab.books WHERE book_id=102;

-- price proc
DELIMITER //
CREATE PROCEDURE library_lab.e12_price_threshold(IN p_threshold DECIMAL(10,2))
BEGIN
    DECLARE done BOOLEAN DEFAULT FALSE;
    DECLARE v_price DECIMAL(10,2);
    DECLARE below_count INT DEFAULT 0;
    DECLARE above_count INT DEFAULT 0;
    DECLARE cur CURSOR FOR SELECT price FROM books WHERE price IS NOT NULL ORDER BY book_id;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET done=TRUE;
    OPEN cur;
    read_prices: LOOP
        FETCH cur INTO v_price;
        IF done THEN LEAVE read_prices; END IF;
        IF v_price < p_threshold THEN
            SET below_count=below_count+1;
        ELSE
            SET above_count=above_count+1;
        END IF;
    END LOOP;
    CLOSE cur;
    SELECT p_threshold AS threshold,below_count AS below_price,above_count AS at_or_above;
END //
DELIMITER ;

-- price call
CALL library_lab.e12_price_threshold(35.00);

-- price verify
SELECT SUM(price<35.00) AS below_price,SUM(price>=35.00) AS at_or_above FROM library_lab.books WHERE price IS NOT NULL;

-- book final
SELECT book_id,title,price,stock FROM library_lab.books ORDER BY book_id;

-- score final
SELECT sid,cid,score FROM score_lab.scores ORDER BY sid,cid;

-- final procedures
SELECT ROUTINE_SCHEMA,ROUTINE_NAME FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA IN ('score_lab','library_lab') AND ROUTINE_NAME LIKE 'e12_%' ORDER BY ROUTINE_SCHEMA,ROUTINE_NAME;

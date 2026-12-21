-- Запускается в psql. COPY TO STDOUT передаёт CSV клиенту.
COPY (
    SELECT stage_name AS "Этап", act_no AS "Номер акта", act_on AS "Дата",
           status AS "Статус", replace(amount::text, '.', ',') AS "Сумма",
           description AS "Работы"
    FROM erp.project_acts WHERE project_id = 1
    ORDER BY act_on DESC, act_no DESC
) TO STDOUT WITH (FORMAT csv, HEADER true, DELIMITER ';', ENCODING 'UTF8');

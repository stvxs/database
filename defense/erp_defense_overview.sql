-- Карточка объекта № 1. Результат содержит четыре группы показателей.
SELECT 'Смета объекта' AS раздел, name AS позиция,
       format('План: %s; факт: %s; отклонение: %s', plan, fact, variance) AS результат
FROM erp.project_budget WHERE project_id = 1
UNION ALL
SELECT 'Этапы', name,
       format('План: %s; факт: %s; отклонение: %s', plan, fact, variance)
FROM erp.stage_budget WHERE project_id = 1
UNION ALL
SELECT 'Материалы', name,
       format('Остаток: %s %s; стоимость: %s', quantity, unit, stock_value)
FROM erp.material_stock WHERE project_id = 1
UNION ALL
SELECT 'Акты', act_no,
       format('%s; %s; сумма: %s', stage_name, status, amount)
FROM erp.project_acts WHERE project_id = 1;

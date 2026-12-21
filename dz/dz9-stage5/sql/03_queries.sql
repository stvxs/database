-- Q1. Карточка объекта 1: план, факт и отклонение каждого этапа, в том числе пустого.
SELECT stage_id, name, plan, fact, variance
FROM erp.stage_budget WHERE project_id = 1 ORDER BY stage_id;

-- Q2. Топ-5 объектов по превышению плана. Объекты без этапов тоже имеют итог в представлении.
SELECT project_id, name, plan, fact, variance
FROM erp.project_budget WHERE variance > 0
ORDER BY variance DESC, project_id LIMIT 5;

-- Q3. Остатки объекта 1. Полностью израсходованные позиции показываются с нулём.
SELECT material_sku, name, unit, quantity, stock_value
FROM erp.material_stock WHERE project_id = 1 ORDER BY material_sku;

-- Q4. Реестр актов объекта 1, первая страница. Номер обеспечивает стабильный порядок при равной дате.
SELECT act_no, act_on, stage_name, status, amount, description
FROM erp.project_acts WHERE project_id = 1
ORDER BY act_on DESC, act_no DESC LIMIT 20;

-- Q5. Назначенные бригады на этапах объекта 1. Повторные назначения показаны отдельно.
SELECT s.name AS stage, c.name AS crew, a.starts_on, a.ends_on
FROM erp.stage AS s
JOIN erp.crew_assignment AS a ON a.stage_id = s.id
JOIN erp.crew AS c ON c.id = a.crew_id
WHERE s.project_id = 1 ORDER BY s.id, a.starts_on, a.id;

-- Q6. Статистика этапов с двумя и более затратами. AVG рассчитывается по записям факта.
SELECT s.id, s.name, count(*) AS cost_count, sum(c.amount) AS total,
       round(avg(c.amount), 2) AS average_cost
FROM erp.stage AS s
JOIN erp.actual_cost AS c ON c.stage_id = s.id
GROUP BY s.id, s.name HAVING count(*) >= 2
ORDER BY total DESC, s.id;

-- Q7. Сопоставление плана и факта по статьям этапа 2. UNION включает статьи из любого источника.
WITH totals AS (
    SELECT cost_item, planned_amount AS plan, 0.00 AS fact
    FROM erp.estimate_item WHERE stage_id = 2
    UNION ALL
    SELECT cost_item, 0.00, amount
    FROM erp.actual_cost WHERE stage_id = 2
), comparison AS (
    SELECT cost_item, sum(plan) AS plan, sum(fact) AS fact FROM totals GROUP BY cost_item
)
SELECT cost_item, plan, fact, fact - plan AS variance,
       CASE WHEN fact > plan THEN 'перерасход'
            WHEN fact = plan THEN 'по плану' ELSE 'ниже плана' END AS assessment
FROM comparison ORDER BY cost_item;

-- Q8. Проверка области доступа бригадира. Два назначения бригады не размножают этап.
SELECT u.login, s.project_id, s.id AS stage_id, s.name
FROM erp.app_user AS u
JOIN erp.project_access AS pa ON pa.user_id = u.id
JOIN erp.stage AS s ON s.project_id = pa.project_id
WHERE u.login = 'foreman_ivan' AND u.role_code = 'foreman'
  AND EXISTS (
      SELECT 1 FROM erp.crew_assignment AS a
      WHERE a.stage_id = s.id AND a.crew_id = u.crew_id
  )
ORDER BY s.project_id, s.id;

-- Q9. Поиск пользователей без закреплённых объектов.
SELECT u.login, u.role_code FROM erp.app_user AS u
WHERE NOT EXISTS (SELECT 1 FROM erp.project_access AS pa WHERE pa.user_id = u.id)
ORDER BY u.login;

-- Q10. Список списаний без связанной затраты. Для целостной базы выборка пуста.
SELECT m.id, m.project_id, m.material_sku
FROM erp.material_movement AS m
LEFT JOIN erp.actual_cost AS c ON c.write_off_id = m.id
WHERE m.kind = 'списание' AND c.id IS NULL ORDER BY m.id;

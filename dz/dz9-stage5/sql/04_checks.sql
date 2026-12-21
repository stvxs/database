-- Проверки для базы, загруженной скриптом 02_seed.sql. Изменения откатываются.
BEGIN;

CREATE FUNCTION pg_temp.expect_error(
    test_id text, command text, expected_state text, expected_constraint text
) RETURNS void LANGUAGE plpgsql AS $$
DECLARE
    actual_state text;
    actual_constraint text;
    actual_column text;
    actual_message text;
BEGIN
    BEGIN
        EXECUTE command;
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS actual_state = RETURNED_SQLSTATE,
            actual_constraint = CONSTRAINT_NAME, actual_column = COLUMN_NAME, actual_message = MESSAGE_TEXT;
        IF actual_state = '23502' THEN
            actual_constraint := actual_column;
        END IF;
        IF actual_state = expected_state AND actual_constraint = expected_constraint THEN
            RAISE NOTICE '% | % | % | %', test_id, actual_state, actual_constraint, actual_message;
            RETURN;
        END IF;
        RAISE;
    END;
    RAISE EXCEPTION '%: ожидалась ошибка % для %', test_id, expected_state, expected_constraint;
END;
$$;

DO $$
DECLARE
    item record;
BEGIN
    FOR item IN SELECT * FROM (VALUES
        ('T01', '23505', 'pk_material', $sql$
            INSERT INTO erp.material VALUES ('CEM', 'Дубликат', 'кг')
        $sql$),
        ('T02', '23503', 'fk_stage_project', $sql$
            INSERT INTO erp.stage (project_id, name, starts_on) VALUES (-1, 'Ошибка', '2026-03-01')
        $sql$),
        ('T03', '23505', 'uq_app_user_login', $sql$
            INSERT INTO erp.app_user (login, full_name, role_code) VALUES ('manager_anna', 'Дубликат', 'manager')
        $sql$),
        ('T04', '23505', 'u1_actual_write_off', $sql$
            INSERT INTO erp.actual_cost (stage_id, cost_item, cost_on, amount, source_document, write_off_id)
            SELECT stage_id, cost_item, cost_on, amount, source_document, write_off_id
            FROM erp.actual_cost WHERE stage_id = 1 AND write_off_id IS NOT NULL
        $sql$),
        ('T05', '23514', 'ck_stage_dates', $sql$
            INSERT INTO erp.stage (project_id, name, starts_on, ends_on)
            VALUES (1, 'Неверный срок', '2026-03-02', '2026-03-01')
        $sql$),
        ('T06', '23514', 'ck_assignment_dates', $sql$
            INSERT INTO erp.crew_assignment (stage_id, crew_id, starts_on, ends_on)
            VALUES (1, 1, '2026-03-02', '2026-03-01')
        $sql$),
        ('T07', '23514', 'ck_user_login', $sql$
            INSERT INTO erp.app_user (login, full_name, role_code) VALUES (' ', 'Неверный логин', 'manager')
        $sql$),
        ('T08', '23514', 'ck_user_role', $sql$
            INSERT INTO erp.app_user (login, full_name, role_code) VALUES ('invalid', 'Неверная роль', 'viewer')
        $sql$),
        ('T09', '23514', 'ck_user_crew', $sql$
            INSERT INTO erp.app_user (login, full_name, role_code) VALUES ('no_crew', 'Нет бригады', 'foreman')
        $sql$),
        ('T10', '23514', 'ck_movement_kind', $sql$
            INSERT INTO erp.material_movement (project_id, material_sku, kind, moved_on, quantity)
            VALUES (1, 'CEM', 'возврат', '2026-03-01', 1)
        $sql$),
        ('T11', '23514', 'ck_movement_quantity', $sql$
            INSERT INTO erp.material_movement
                (project_id, material_sku, kind, moved_on, quantity, supplier_id, unit_price)
            VALUES (1, 'CEM', 'приход', '2026-03-01', 0, 1, 100)
        $sql$),
        ('T12', '23514', 'ck_movement_details', $sql$
            INSERT INTO erp.material_movement
                (project_id, material_sku, kind, moved_on, quantity, supplier_id, unit_price)
            VALUES (1, 'CEM', 'приход', '2026-03-01', 1, 1, NULL)
        $sql$),
        ('T13', '23514', 'ck_movement_details', $sql$
            INSERT INTO erp.material_movement (project_id, material_sku, kind, moved_on, quantity)
            VALUES (1, 'CEM', 'списание', '2026-03-01', 1)
        $sql$),
        ('T14', '23514', 'ck_estimate_amount', $sql$
            INSERT INTO erp.estimate_item (stage_id, cost_item, planned_amount) VALUES (1, 'Ошибка', -1)
        $sql$),
        ('T15', '23514', 'ck_actual_amount', $sql$
            INSERT INTO erp.actual_cost (stage_id, cost_item, cost_on, amount, source_document)
            VALUES (1, 'Ошибка', '2026-03-01', -1, 'ТЕСТ')
        $sql$),
        ('T16', '23514', 'ck_act_status', $sql$
            INSERT INTO erp.work_act (act_no, stage_id, act_on, status, description, amount)
            VALUES ('ТЕСТ', 1, '2026-03-01', 'архив', 'Ошибка', 0)
        $sql$),
        ('T17', '23514', 'ck_act_amount', $sql$
            INSERT INTO erp.work_act (act_no, stage_id, act_on, description, amount)
            VALUES ('ТЕСТ', 1, '2026-03-01', 'Ошибка', 'NaN')
        $sql$),
        ('T18', '23514', 'tr_assignment_bounds', $sql$
            INSERT INTO erp.crew_assignment (stage_id, crew_id, starts_on)
            VALUES (1, 1, '2026-04-01')
        $sql$),
        ('T19', '23514', 'tr_stage_bounds', $sql$
            UPDATE erp.stage SET ends_on = DATE '2026-03-20' WHERE id = 1
        $sql$),
        ('T20', '23514', 'tr_act_transition', $sql$
            INSERT INTO erp.work_act (act_no, stage_id, act_on, status, description, amount)
            VALUES ('ТЕСТ', 1, '2026-03-01', 'утверждён', 'Ошибка', 0)
        $sql$),
        ('T21', '23514', 'tr_act_transition', $sql$
            UPDATE erp.work_act SET status = 'черновик' WHERE act_no = 'АКТ-001'
        $sql$),
        ('T22', '23514', 'stock_sufficient', $sql$
            SELECT erp.post_movement(1, 'CEM', 'списание', DATE '2026-03-05', 16,
                p_stage_id => 1, p_source_document => 'ТЕСТ')
        $sql$),
        ('T23', '23503', 'fk_movement_stage', $sql$
            SELECT erp.post_movement(1, 'CEM', 'списание', DATE '2026-03-05', 1,
                p_stage_id => 4, p_source_document => 'ТЕСТ')
        $sql$),
        ('T24', '23503', 'fk_actual_write_off', $sql$
            INSERT INTO erp.actual_cost (stage_id, cost_item, cost_on, amount, source_document, write_off_id)
            SELECT 1, 'Ошибка', DATE '2026-03-01', 0, 'ТЕСТ', min(id)
            FROM erp.material_movement WHERE project_id = 1 AND material_sku = 'CEM' AND kind = 'приход'
        $sql$),
        ('T25', '23505', 'pk_project_access', $sql$
            INSERT INTO erp.project_access (user_id, project_id) VALUES (1, 1)
        $sql$),
        ('T26', '23503', 'fk_access_user', $sql$
            INSERT INTO erp.project_access (user_id, project_id) VALUES (-1, 1)
        $sql$),
        ('T27', '23502', 'address', $sql$
            INSERT INTO erp.project (name, address) VALUES ('ТЕСТ', NULL)
        $sql$)
    ) AS tests(test_id, expected_state, expected_constraint, command)
    LOOP
        -- Контроль текущих строк непосредственно перед проверками UPDATE.
        IF item.test_id = 'T19' THEN
            RAISE NOTICE 'T19 до UPDATE: %', (SELECT row(id, starts_on, ends_on) FROM erp.stage WHERE id = 1);
        ELSIF item.test_id = 'T21' THEN
            RAISE NOTICE 'T21 до UPDATE: %', (SELECT row(act_no, status) FROM erp.work_act WHERE act_no = 'АКТ-001');
        END IF;
        PERFORM pg_temp.expect_error(item.test_id, item.command, item.expected_state, item.expected_constraint);
    END LOOP;
END;
$$;

DO $$
DECLARE
    checked_id bigint;
    first_cent_id bigint;
    last_cent_id bigint;
BEGIN
    IF NOT EXISTS (SELECT 1 FROM erp.material_stock
                   WHERE project_id = 1 AND material_sku = 'CEM' AND quantity = 15 AND stock_value = 1650)
        OR NOT EXISTS (SELECT 1 FROM erp.stage_budget
                       WHERE stage_id = 1 AND plan = 600 AND fact = 550 AND variance = -50)
        OR NOT EXISTS (SELECT 1 FROM erp.stage_budget
                       WHERE stage_id = 3 AND plan = 0 AND fact = 0 AND variance = 0)
        OR NOT EXISTS (SELECT 1 FROM erp.project_budget
                       WHERE project_id = 1 AND plan = 950 AND fact = 775 AND variance = -175)
        OR NOT EXISTS (SELECT 1 FROM erp.project_budget
                       WHERE project_id = 12 AND plan = 0 AND fact = 0 AND variance = 0)
        OR NOT EXISTS (SELECT 1 FROM erp.material_stock
                       WHERE project_id = 2 AND material_sku = 'GRAVEL' AND quantity = 0 AND stock_value = 0)
        OR (SELECT array_agg(c.amount ORDER BY m.id)
            FROM erp.material_movement AS m JOIN erp.actual_cost AS c ON c.write_off_id = m.id
            WHERE m.project_id = 2 AND m.material_sku = 'GRAVEL')
            IS DISTINCT FROM ARRAY[0.33, 0.67]
        OR NOT EXISTS (SELECT 1 FROM erp.project_acts
                       WHERE act_no = 'АКТ-001' AND project_id = 1 AND status = 'утверждён' AND amount = 800) THEN
        RAISE EXCEPTION 'P01: контрольные суммы, нулевой остаток или реестр не совпали';
    END IF;
    RAISE NOTICE 'P01 | Сметы, суммы списаний, нулевые остатки и утверждённый акт совпали';

    checked_id := erp.post_movement(1, 'CEM', 'списание', DATE '2026-03-07', 15,
        p_stage_id => 1, p_source_document => 'ТЕСТ-ПОЛНОЕ');
    IF NOT EXISTS (SELECT 1 FROM erp.actual_cost
                   WHERE write_off_id = checked_id AND stage_id = 1 AND amount = 1650)
        OR NOT EXISTS (SELECT 1 FROM erp.material_stock
                       WHERE project_id = 1 AND material_sku = 'CEM' AND quantity = 0 AND stock_value = 0) THEN
        RAISE EXCEPTION 'P02: неверный результат полного списания';
    END IF;
    RAISE NOTICE 'P02 | Полное списание сняло 15 кг и 1650, создана одна связанная затрата';

    PERFORM erp.post_movement(11, 'PAINT', 'приход', DATE '2026-03-02', 2,
                             p_supplier_id => 12, p_unit_price => 0.0050);
    first_cent_id := erp.post_movement(11, 'PAINT', 'списание', DATE '2026-03-03', 1,
        p_stage_id => 13, p_source_document => 'ТЕСТ-ОКРУГЛЕНИЕ-1');
    last_cent_id := erp.post_movement(11, 'PAINT', 'списание', DATE '2026-03-03', 1,
        p_stage_id => 13, p_source_document => 'ТЕСТ-ОКРУГЛЕНИЕ-2');
    IF NOT EXISTS (SELECT 1 FROM erp.actual_cost WHERE write_off_id = first_cent_id AND amount = 0.01)
        OR NOT EXISTS (SELECT 1 FROM erp.actual_cost WHERE write_off_id = last_cent_id AND amount = 0)
        OR NOT EXISTS (SELECT 1 FROM erp.material_stock
                       WHERE project_id = 11 AND material_sku = 'PAINT' AND quantity = 0 AND stock_value = 0)
    THEN
        RAISE EXCEPTION 'P03: неверное округление половины копейки';
    END IF;
    RAISE NOTICE 'P03 | Половина копейки округлена до 0,01, остаток стоимости закрыт';
END;
$$;

ROLLBACK;

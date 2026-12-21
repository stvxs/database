BEGIN;

CREATE SCHEMA erp;

CREATE TABLE erp.project (
    id integer GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_project PRIMARY KEY,
    name text NOT NULL,
    address text NOT NULL
);

CREATE TABLE erp.stage (
    id integer GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_stage PRIMARY KEY,
    project_id integer NOT NULL,
    name text NOT NULL,
    starts_on date NOT NULL,
    ends_on date,
    CONSTRAINT uq_stage_project UNIQUE (id, project_id),
    CONSTRAINT ck_stage_dates CHECK (ends_on IS NULL OR ends_on >= starts_on),
    CONSTRAINT fk_stage_project FOREIGN KEY (project_id)
        REFERENCES erp.project (id) ON UPDATE RESTRICT ON DELETE RESTRICT
);

CREATE TABLE erp.crew (
    id integer GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_crew PRIMARY KEY,
    name text NOT NULL
);

CREATE TABLE erp.crew_assignment (
    id integer GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_crew_assignment PRIMARY KEY,
    stage_id integer NOT NULL,
    crew_id integer NOT NULL,
    starts_on date NOT NULL,
    ends_on date,
    CONSTRAINT ck_assignment_dates CHECK (ends_on IS NULL OR ends_on >= starts_on),
    CONSTRAINT fk_assignment_stage FOREIGN KEY (stage_id)
        REFERENCES erp.stage (id) ON UPDATE RESTRICT ON DELETE RESTRICT,
    CONSTRAINT fk_assignment_crew FOREIGN KEY (crew_id)
        REFERENCES erp.crew (id) ON UPDATE RESTRICT ON DELETE RESTRICT
);

CREATE TABLE erp.app_user (
    id integer GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_app_user PRIMARY KEY,
    login varchar(64) NOT NULL,
    full_name text NOT NULL,
    role_code varchar(12) NOT NULL,
    crew_id integer,
    CONSTRAINT uq_app_user_login UNIQUE (login),
    CONSTRAINT ck_user_login CHECK (login <> '' AND login = btrim(login)),
    CONSTRAINT ck_user_role CHECK (role_code IN ('manager', 'storekeeper', 'foreman', 'accountant')),
    CONSTRAINT ck_user_crew CHECK ((role_code = 'foreman') = (crew_id IS NOT NULL)),
    CONSTRAINT fk_user_crew FOREIGN KEY (crew_id)
        REFERENCES erp.crew (id) ON UPDATE RESTRICT ON DELETE RESTRICT
);

CREATE TABLE erp.project_access (
    user_id integer,
    project_id integer,
    CONSTRAINT pk_project_access PRIMARY KEY (user_id, project_id),
    CONSTRAINT fk_access_user FOREIGN KEY (user_id)
        REFERENCES erp.app_user (id) ON UPDATE RESTRICT ON DELETE RESTRICT,
    CONSTRAINT fk_access_project FOREIGN KEY (project_id)
        REFERENCES erp.project (id) ON UPDATE RESTRICT ON DELETE RESTRICT
);

CREATE TABLE erp.material (
    sku varchar(64) COLLATE "C" CONSTRAINT pk_material PRIMARY KEY,
    name text NOT NULL,
    unit text NOT NULL
);

CREATE TABLE erp.supplier (
    id integer GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_supplier PRIMARY KEY,
    name text NOT NULL
);

CREATE TABLE erp.material_movement (
    id bigint GENERATED ALWAYS AS IDENTITY (CACHE 1) CONSTRAINT pk_material_movement PRIMARY KEY,
    project_id integer NOT NULL,
    material_sku varchar(64) COLLATE "C" NOT NULL,
    kind varchar(10) NOT NULL,
    moved_on date NOT NULL,
    quantity numeric(16,3) NOT NULL,
    supplier_id integer,
    stage_id integer,
    unit_price numeric(16,4),
    CONSTRAINT uq_movement_stage UNIQUE (id, stage_id),
    CONSTRAINT ck_movement_kind CHECK (kind IN ('приход', 'списание')),
    CONSTRAINT ck_movement_quantity CHECK (quantity > 0 AND quantity <> 'NaN'::numeric),
    CONSTRAINT ck_movement_details CHECK (CASE kind
        WHEN 'приход' THEN supplier_id IS NOT NULL AND stage_id IS NULL
            AND unit_price IS NOT NULL AND unit_price >= 0 AND unit_price <> 'NaN'::numeric
        WHEN 'списание' THEN supplier_id IS NULL AND stage_id IS NOT NULL AND unit_price IS NULL
        ELSE true END
    ),
    CONSTRAINT fk_movement_project FOREIGN KEY (project_id)
        REFERENCES erp.project (id) ON UPDATE RESTRICT ON DELETE RESTRICT,
    CONSTRAINT fk_movement_material FOREIGN KEY (material_sku)
        REFERENCES erp.material (sku) ON UPDATE RESTRICT ON DELETE RESTRICT,
    CONSTRAINT fk_movement_supplier FOREIGN KEY (supplier_id)
        REFERENCES erp.supplier (id) ON UPDATE RESTRICT ON DELETE RESTRICT,
    CONSTRAINT fk_movement_stage FOREIGN KEY (stage_id, project_id)
        REFERENCES erp.stage (id, project_id) ON UPDATE RESTRICT ON DELETE RESTRICT
);

CREATE TABLE erp.estimate_item (
    id integer GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_estimate_item PRIMARY KEY,
    stage_id integer NOT NULL,
    cost_item text NOT NULL,
    planned_amount numeric(20,2) NOT NULL,
    CONSTRAINT ck_estimate_amount CHECK (planned_amount >= 0 AND planned_amount <> 'NaN'::numeric),
    CONSTRAINT fk_estimate_stage FOREIGN KEY (stage_id)
        REFERENCES erp.stage (id) ON UPDATE RESTRICT ON DELETE RESTRICT
);

CREATE TABLE erp.actual_cost (
    id bigint GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_actual_cost PRIMARY KEY,
    stage_id integer NOT NULL,
    cost_item text NOT NULL,
    cost_on date NOT NULL,
    amount numeric(20,2) NOT NULL,
    source_document text NOT NULL,
    write_off_id bigint,
    CONSTRAINT ck_actual_amount CHECK (amount >= 0 AND amount <> 'NaN'::numeric),
    CONSTRAINT fk_actual_stage FOREIGN KEY (stage_id)
        REFERENCES erp.stage (id) ON UPDATE RESTRICT ON DELETE RESTRICT,
    CONSTRAINT fk_actual_write_off FOREIGN KEY (write_off_id, stage_id)
        REFERENCES erp.material_movement (id, stage_id) ON UPDATE RESTRICT ON DELETE RESTRICT
);

CREATE TABLE erp.work_act (
    act_no varchar(64) CONSTRAINT pk_work_act PRIMARY KEY,
    stage_id integer NOT NULL,
    act_on date NOT NULL,
    status varchar(12) NOT NULL DEFAULT 'черновик',
    description text NOT NULL,
    amount numeric(20,2) NOT NULL,
    CONSTRAINT ck_act_status CHECK (status IN ('черновик', 'утверждён')),
    CONSTRAINT ck_act_amount CHECK (amount <> 'NaN'::numeric),
    CONSTRAINT fk_act_stage FOREIGN KEY (stage_id)
        REFERENCES erp.stage (id) ON UPDATE RESTRICT ON DELETE RESTRICT
);

CREATE INDEX ix_stage_project ON erp.stage (project_id, id);
CREATE INDEX ix_assignment_stage ON erp.crew_assignment (stage_id);
CREATE INDEX ix_assignment_crew ON erp.crew_assignment (crew_id);
CREATE INDEX ix_app_user_crew ON erp.app_user (crew_id);
CREATE INDEX ix_access_project ON erp.project_access (project_id);
CREATE INDEX ix_movement_pair ON erp.material_movement (project_id, material_sku, id);
CREATE INDEX ix_movement_material ON erp.material_movement (material_sku);
CREATE INDEX ix_movement_supplier ON erp.material_movement (supplier_id);
CREATE INDEX ix_movement_stage ON erp.material_movement (stage_id, project_id);
CREATE INDEX ix_estimate_stage ON erp.estimate_item (stage_id);
CREATE INDEX ix_actual_stage ON erp.actual_cost (stage_id);
CREATE UNIQUE INDEX u1_actual_write_off ON erp.actual_cost (write_off_id)
    WHERE write_off_id IS NOT NULL;
CREATE INDEX ix_act_stage_date ON erp.work_act (stage_id, act_on DESC, act_no DESC);

CREATE FUNCTION erp.check_assignment_bounds() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    stage_start date;
    stage_end date;
BEGIN
    SELECT starts_on, ends_on INTO stage_start, stage_end
    FROM erp.stage WHERE id = NEW.stage_id FOR SHARE;

    IF NEW.starts_on < stage_start
        OR (stage_end IS NOT NULL
            AND (NEW.starts_on > stage_end OR NEW.ends_on > stage_end)) THEN
        RAISE EXCEPTION 'Назначение выходит за сроки этапа'
            USING ERRCODE = '23514', CONSTRAINT = 'tr_assignment_bounds';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER tr_assignment_bounds
BEFORE INSERT OR UPDATE OF stage_id, starts_on, ends_on ON erp.crew_assignment
FOR EACH ROW EXECUTE FUNCTION erp.check_assignment_bounds();

CREATE FUNCTION erp.check_stage_bounds() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM erp.crew_assignment AS a
        WHERE a.stage_id = NEW.id
          AND (a.starts_on < NEW.starts_on OR (NEW.ends_on IS NOT NULL
              AND (a.starts_on > NEW.ends_on OR a.ends_on > NEW.ends_on)))
    ) THEN
        RAISE EXCEPTION 'Новые даты этапа выходят за границы существующих назначений'
            USING ERRCODE = '23514', CONSTRAINT = 'tr_stage_bounds';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER tr_stage_bounds
BEFORE UPDATE OF starts_on, ends_on ON erp.stage
FOR EACH ROW EXECUTE FUNCTION erp.check_stage_bounds();

CREATE FUNCTION erp.check_act_transition() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'INSERT' AND NEW.status = 'утверждён' THEN
        RAISE EXCEPTION 'Акт создаётся черновиком'
            USING ERRCODE = '23514', CONSTRAINT = 'tr_act_transition';
    END IF;
    IF TG_OP = 'UPDATE' AND OLD.status = 'утверждён' AND NEW.status = 'черновик' THEN
        RAISE EXCEPTION 'Утверждённый акт нельзя вернуть в черновик'
            USING ERRCODE = '23514', CONSTRAINT = 'tr_act_transition';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER tr_act_transition
BEFORE INSERT OR UPDATE OF status ON erp.work_act
FOR EACH ROW EXECUTE FUNCTION erp.check_act_transition();

CREATE FUNCTION erp.post_movement(
    p_project_id integer, p_material_sku text, p_kind text, p_moved_on date,
    p_quantity numeric, p_supplier_id integer DEFAULT NULL, p_stage_id integer DEFAULT NULL,
    p_unit_price numeric DEFAULT NULL, p_source_document text DEFAULT NULL
) RETURNS bigint
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = pg_catalog, pg_temp AS $$
DECLARE
    movement_id bigint;
    current_qty numeric;
    current_value numeric;
    cost_amount numeric(20,2);
BEGIN
    IF current_setting('transaction_isolation') <> 'read committed' THEN
        RAISE EXCEPTION 'Проведение требует READ COMMITTED' USING ERRCODE = '25000';
    END IF;
    IF p_project_id IS NULL OR p_material_sku IS NULL OR p_moved_on IS NULL
        OR p_kind IS NULL OR p_kind NOT IN ('приход', 'списание') THEN
        RAISE EXCEPTION 'Требуются объект, материал, дата и допустимый вид движения' USING ERRCODE = '22023';
    END IF;
    IF p_quantity IS NULL OR p_quantity IN ('NaN'::numeric, 'Infinity'::numeric)
        OR p_quantity <= 0 OR p_quantity <> round(p_quantity, 3) THEN
        RAISE EXCEPTION 'Требуется положительное конечное количество с точностью до 0,001'
            USING ERRCODE = '22023';
    END IF;
    IF p_kind = 'приход' AND (p_unit_price IS NULL OR p_unit_price < 0
        OR p_unit_price IN ('NaN'::numeric, 'Infinity'::numeric)
        OR p_unit_price <> round(p_unit_price, 4)) THEN
        RAISE EXCEPTION 'Требуется конечная неотрицательная цена с точностью до 0,0001'
            USING ERRCODE = '22023';
    END IF;
    IF p_kind = 'списание' AND (p_source_document IS NULL OR btrim(p_source_document) = '') THEN
        RAISE EXCEPTION 'Требуется документ-основание списания' USING ERRCODE = '22023';
    END IF;

    PERFORM pg_advisory_xact_lock(hashtextextended(
        p_project_id::text || ':' || p_material_sku, 0));

    IF p_kind = 'списание' THEN
        SELECT coalesce(sum(CASE m.kind WHEN 'приход' THEN m.quantity ELSE -m.quantity END), 0),
               coalesce(sum(CASE m.kind WHEN 'приход' THEN round(m.quantity * m.unit_price, 2)
                   ELSE -a.amount END), 0)
        INTO current_qty, current_value
        FROM erp.material_movement AS m
        LEFT JOIN erp.actual_cost AS a ON a.write_off_id = m.id
        WHERE m.project_id = p_project_id AND m.material_sku = p_material_sku;

        IF p_quantity > current_qty THEN
            RAISE EXCEPTION 'Недостаточный остаток: доступно %, запрошено %', current_qty, p_quantity
                USING ERRCODE = '23514', CONSTRAINT = 'stock_sufficient';
        END IF;

        IF p_quantity = current_qty THEN
            cost_amount := current_value;
        ELSE
            -- Сумма в копейках. При ровно половине копейки округление вверх.
            cost_amount := div(
                2 * p_quantity * current_value * 100 + current_qty, 2 * current_qty
            ) * 0.01;
        END IF;
    END IF;

    INSERT INTO erp.material_movement
        (project_id, material_sku, kind, moved_on, quantity, supplier_id, stage_id, unit_price)
    VALUES (p_project_id, p_material_sku, p_kind, p_moved_on, p_quantity,
            p_supplier_id, p_stage_id, p_unit_price)
    RETURNING id INTO movement_id;

    IF p_kind = 'списание' THEN
        INSERT INTO erp.actual_cost (stage_id, cost_item, cost_on, amount, source_document, write_off_id)
        VALUES (p_stage_id, 'Материалы', p_moved_on, cost_amount, p_source_document, movement_id);
    END IF;
    RETURN movement_id;
END;
$$;

REVOKE EXECUTE ON FUNCTION erp.post_movement(integer, text, text, date, numeric, integer, integer,
    numeric, text) FROM PUBLIC;

CREATE VIEW erp.stage_budget AS
WITH planned AS (
    SELECT stage_id, sum(planned_amount) AS plan FROM erp.estimate_item GROUP BY stage_id
), spent AS (
    SELECT stage_id, sum(amount) AS fact FROM erp.actual_cost GROUP BY stage_id
)
SELECT s.id AS stage_id, s.project_id, s.name,
       coalesce(p.plan, 0.00) AS plan, coalesce(a.fact, 0.00) AS fact,
       coalesce(a.fact, 0.00) - coalesce(p.plan, 0.00) AS variance
FROM erp.stage AS s
LEFT JOIN planned AS p ON p.stage_id = s.id
LEFT JOIN spent AS a ON a.stage_id = s.id;

CREATE VIEW erp.project_budget AS
SELECT p.id AS project_id, p.name, coalesce(sum(s.plan), 0.00) AS plan,
       coalesce(sum(s.fact), 0.00) AS fact, coalesce(sum(s.variance), 0.00) AS variance
FROM erp.project AS p
LEFT JOIN erp.stage_budget AS s ON s.project_id = p.id
GROUP BY p.id;

CREATE VIEW erp.material_stock AS
SELECT m.project_id, m.material_sku, d.name, d.unit,
       sum(CASE m.kind WHEN 'приход' THEN m.quantity ELSE -m.quantity END) AS quantity,
       sum(CASE m.kind WHEN 'приход' THEN round(m.quantity * m.unit_price, 2)
           ELSE a.amount * -1 END) AS stock_value
FROM erp.material_movement AS m
JOIN erp.material AS d ON d.sku = m.material_sku
LEFT JOIN erp.actual_cost AS a ON a.write_off_id = m.id
GROUP BY m.project_id, m.material_sku, d.name, d.unit;

CREATE VIEW erp.project_acts AS
SELECT s.project_id, a.stage_id, s.name AS stage_name, a.act_no, a.act_on,
       a.description, a.status, a.amount
FROM erp.work_act AS a
JOIN erp.stage AS s ON s.id = a.stage_id;

COMMIT;

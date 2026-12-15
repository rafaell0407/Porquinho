-- Gerar períodos futuros (RF032, RN057; 12/12/2026).
--  * recurrence_horizons: até que data o usuário autorizou gerar recorrências.
--  * generate_recurrence_until(op, data): avança o horizonte e gera.
--  * Alterar ou parar uma recorrência atualiza as ocorrências futuras
--    intocadas (pendentes e iguais ao modelo antigo); a primeira ocorrência
--    (o lançamento que originou a repetição) nunca muda.
--  * "Apagar todos os lançamentos" zera o horizonte e não propaga.
-- Migrations anteriores não mudam.
BEGIN;

CREATE TABLE public.recurrence_horizons (
    owner_id UUID PRIMARY KEY REFERENCES auth.users (id) ON DELETE CASCADE,
    id UUID NOT NULL,
    generated_until DATE NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CHECK (id = owner_id)
);
ALTER TABLE public.recurrence_horizons ENABLE ROW LEVEL SECURITY;
CREATE POLICY porquinho_read_own ON public.recurrence_horizons
    FOR SELECT TO authenticated USING (owner_id = (SELECT auth.uid()));
REVOKE ALL ON public.recurrence_horizons FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.recurrence_horizons TO authenticated;

CREATE OR REPLACE FUNCTION public.generate_due_recurrence_occurrences(p_operation_id UUID)
RETURNS JSONB
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
    v_owner UUID := auth.uid();
    v_zone TEXT;
    v_today DATE;
    v_limit DATE;
    v_request JSONB;
    v_hash BYTEA;
    v_saved_hash BYTEA;
    v_saved JSONB;
    v_response JSONB;
    v_month DATE;
    v_scheduled DATE;
    v_template RECORD;
    v_entry RECORD;
    v_occurrences JSONB := '[]'::JSONB;
    v_income_count INTEGER := 0;
    v_expense_count INTEGER := 0;
    v_investment_count INTEGER := 0;
BEGIN
    IF v_owner IS NULL THEN
        RAISE EXCEPTION 'authentication is required' USING ERRCODE='invalid_authorization_specification';
    END IF;
    IF p_operation_id IS NULL THEN
        RAISE EXCEPTION 'operation id is required' USING ERRCODE='invalid_parameter_value';
    END IF;

    v_request := pg_catalog.jsonb_build_object('operation','generate_due_recurrence_occurrences');
    v_hash := pg_catalog.decode(pg_catalog.md5(pg_catalog.convert_to(v_request::TEXT,'UTF8')),'hex');
    INSERT INTO public.applied_sync_operations(owner_id,idempotency_key,content_hash,result_payload)
    VALUES(v_owner,p_operation_id,v_hash,pg_catalog.jsonb_build_object('request',v_request,'response',NULL))
    ON CONFLICT(owner_id,idempotency_key) DO NOTHING;
    IF NOT FOUND THEN
        SELECT op.content_hash,op.result_payload INTO v_saved_hash,v_saved
        FROM public.applied_sync_operations op
        WHERE op.owner_id=v_owner AND op.idempotency_key=p_operation_id FOR UPDATE;
        IF v_saved_hash IS DISTINCT FROM v_hash OR v_saved->'request' IS DISTINCT FROM v_request THEN
            RAISE EXCEPTION 'idempotency key reused with different content' USING ERRCODE='invalid_parameter_value';
        END IF;
        RETURN v_saved->'response';
    END IF;

    SELECT COALESCE(pref.time_zone_id,'America/Sao_Paulo') INTO v_zone
    FROM public.user_preferences pref WHERE pref.owner_id=v_owner;
    v_zone := COALESCE(v_zone,'America/Sao_Paulo');
    v_today := pg_catalog.timezone(v_zone,pg_catalog.clock_timestamp())::DATE;
    -- Períodos futuros autorizados pelo usuário (RN057).
    v_limit := GREATEST(v_today, COALESCE((SELECT h.generated_until
        FROM public.recurrence_horizons h WHERE h.owner_id=v_owner), v_today));

    -- Receitas: pendentes, sem período (só contam ao confirmar).
    FOR v_template IN
        SELECT t.* FROM public.income_recurrence_templates t
        WHERE t.owner_id=v_owner AND t.is_active AND t.frequency='monthly'
        ORDER BY t.id FOR UPDATE
    LOOP
        v_month := pg_catalog.date_trunc('month',v_template.starts_on)::DATE;
        WHILE v_month <= pg_catalog.date_trunc('month',v_limit)::DATE LOOP
            v_scheduled := public.recurrence_monthly_date(v_month,v_template.monthly_reference_day);
            IF v_scheduled >= v_template.starts_on AND v_scheduled <= v_limit
                AND NOT EXISTS (
                    SELECT 1 FROM public.income_entries e
                    WHERE e.owner_id=v_owner AND e.recurrence_template_id=v_template.id
                      AND e.scheduled_for_date >= v_month
                      AND e.scheduled_for_date < (v_month + INTERVAL '1 month')::DATE)
            THEN
                INSERT INTO public.income_entries(owner_id,id,description,amount_centavos,status,category_id,subcategory_id,
                    recurrence_template_id,scheduled_for_date)
                VALUES(v_owner,public.recurrence_occurrence_id(v_template.id,v_scheduled),v_template.description,
                    v_template.default_amount_centavos,'pending',v_template.category_id,v_template.subcategory_id,
                    v_template.id,v_scheduled)
                ON CONFLICT DO NOTHING
                RETURNING * INTO v_entry;
                IF FOUND THEN
                    INSERT INTO public.audit_events(owner_id,id,entity_type,entity_id,operation,actor_id,new_values,operation_id)
                    VALUES(v_owner,pg_catalog.gen_random_uuid(),'income_entry',v_entry.id,'create',v_owner,pg_catalog.to_jsonb(v_entry),p_operation_id);
                    v_income_count := v_income_count+1;
                    v_occurrences := v_occurrences || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object(
                        'kind','income','id',v_entry.id,'scheduled_for_date',v_scheduled));
                END IF;
            END IF;
            v_month := (v_month + INTERVAL '1 month')::DATE;
        END LOOP;
    END LOOP;

    -- Despesas: contam ao gerar, no período da data programada.
    FOR v_template IN
        SELECT t.* FROM public.expense_recurrence_templates t
        WHERE t.owner_id=v_owner AND t.is_active AND t.frequency='monthly'
        ORDER BY t.id FOR UPDATE
    LOOP
        v_month := pg_catalog.date_trunc('month',v_template.starts_on)::DATE;
        WHILE v_month <= pg_catalog.date_trunc('month',v_limit)::DATE LOOP
            v_scheduled := public.recurrence_monthly_date(v_month,v_template.monthly_reference_day);
            IF v_scheduled >= v_template.starts_on AND v_scheduled <= v_limit
                AND NOT EXISTS (
                    SELECT 1 FROM public.expense_entries e
                    WHERE e.owner_id=v_owner AND e.recurrence_template_id=v_template.id
                      AND e.scheduled_for_date >= v_month
                      AND e.scheduled_for_date < (v_month + INTERVAL '1 month')::DATE)
            THEN
                INSERT INTO public.expense_entries(owner_id,id,description,amount_centavos,competence_on,due_on,status,category_id,
                    subcategory_id,recurrence_template_id,scheduled_for_date)
                VALUES(v_owner,public.recurrence_occurrence_id(v_template.id,v_scheduled),v_template.description,
                    v_template.default_amount_centavos,v_scheduled,v_scheduled,'pending',v_template.category_id,
                    v_template.subcategory_id,v_template.id,v_scheduled)
                ON CONFLICT DO NOTHING
                RETURNING * INTO v_entry;
                IF FOUND THEN
                    INSERT INTO public.audit_events(owner_id,id,entity_type,entity_id,operation,actor_id,new_values,operation_id)
                    VALUES(v_owner,pg_catalog.gen_random_uuid(),'expense_entry',v_entry.id,'create',v_owner,pg_catalog.to_jsonb(v_entry),p_operation_id);
                    v_expense_count := v_expense_count+1;
                    v_occurrences := v_occurrences || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object(
                        'kind','expense','id',v_entry.id,'scheduled_for_date',v_scheduled));
                END IF;
            END IF;
            v_month := (v_month + INTERVAL '1 month')::DATE;
        END LOOP;
    END LOOP;

    -- Investimentos (Fase 6, D7/D9): contam ao gerar, sem confirmação.
    FOR v_template IN
        SELECT t.* FROM public.investment_recurrence_templates t
        WHERE t.owner_id=v_owner AND t.is_active AND t.frequency='monthly'
        ORDER BY t.id FOR UPDATE
    LOOP
        v_month := pg_catalog.date_trunc('month',v_template.starts_on)::DATE;
        WHILE v_month <= pg_catalog.date_trunc('month',v_limit)::DATE LOOP
            v_scheduled := public.recurrence_monthly_date(v_month,v_template.monthly_reference_day);
            IF v_scheduled >= v_template.starts_on AND v_scheduled <= v_limit
                AND NOT EXISTS (
                    SELECT 1 FROM public.investment_allocations e
                    WHERE e.owner_id=v_owner AND e.recurrence_template_id=v_template.id
                      AND e.scheduled_for_date >= v_month
                      AND e.scheduled_for_date < (v_month + INTERVAL '1 month')::DATE)
            THEN
                INSERT INTO public.investment_allocations(owner_id,id,amount_centavos,allocated_on,
                    recurrence_template_id,scheduled_for_date)
                VALUES(v_owner,public.recurrence_occurrence_id(v_template.id,v_scheduled),v_template.default_amount_centavos,
                    v_scheduled,v_template.id,v_scheduled)
                ON CONFLICT DO NOTHING
                RETURNING * INTO v_entry;
                IF FOUND THEN
                    INSERT INTO public.audit_events(owner_id,id,entity_type,entity_id,operation,actor_id,new_values,operation_id)
                    VALUES(v_owner,pg_catalog.gen_random_uuid(),'investment_allocation',v_entry.id,'create',v_owner,pg_catalog.to_jsonb(v_entry),p_operation_id);
                    v_investment_count := v_investment_count+1;
                    v_occurrences := v_occurrences || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object(
                        'kind','investment','id',v_entry.id,'scheduled_for_date',v_scheduled));
                END IF;
            END IF;
            v_month := (v_month + INTERVAL '1 month')::DATE;
        END LOOP;
    END LOOP;

    v_response := pg_catalog.jsonb_build_object('status','applied','calendar_date',v_today,
        'income_created',v_income_count,'expense_created',v_expense_count,
        'investment_created',v_investment_count,'occurrences',v_occurrences);
    UPDATE public.applied_sync_operations op
    SET result_payload=pg_catalog.jsonb_build_object('request',v_request,'response',v_response),applied_at=pg_catalog.clock_timestamp()
    WHERE op.owner_id=v_owner AND op.idempotency_key=p_operation_id;
    RETURN v_response;
END;
$function$;

CREATE FUNCTION public.generate_recurrence_until(p_operation_id UUID, p_until DATE)
RETURNS JSONB
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
    v_owner UUID := auth.uid();
BEGIN
    IF v_owner IS NULL THEN
        RAISE EXCEPTION 'authentication is required' USING ERRCODE='invalid_authorization_specification';
    END IF;
    IF p_operation_id IS NULL OR p_until IS NULL
        OR p_until > (pg_catalog.clock_timestamp() + INTERVAL '10 years')::DATE THEN
        RAISE EXCEPTION 'operation id and a date up to 10 years ahead are required'
            USING ERRCODE='invalid_parameter_value';
    END IF;
    INSERT INTO public.recurrence_horizons AS h (owner_id, id, generated_until)
    VALUES (v_owner, v_owner, p_until)
    ON CONFLICT (owner_id) DO UPDATE
    SET generated_until = EXCLUDED.generated_until, updated_at = pg_catalog.clock_timestamp()
    WHERE h.generated_until < EXCLUDED.generated_until;
    RETURN public.generate_due_recurrence_occurrences(p_operation_id);
END;
$function$;
ALTER FUNCTION public.generate_recurrence_until(UUID, DATE) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.generate_recurrence_until(UUID, DATE) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.generate_recurrence_until(UUID, DATE) TO authenticated;

-- Propaga a alteração do modelo às ocorrências futuras intocadas.
CREATE FUNCTION public.propagate_recurrence_template_change()
RETURNS TRIGGER
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
    v_old JSONB := pg_catalog.to_jsonb(OLD);
    v_new JSONB := pg_catalog.to_jsonb(NEW);
    v_stop BOOLEAN := OLD.is_active AND NOT NEW.is_active;
    v_today DATE;
    v_date DATE;
    v_table TEXT := TG_ARGV[0];
    v_entity TEXT := TG_ARGV[1];
    v_row RECORD;
    v_after JSONB;
BEGIN
    IF pg_catalog.current_setting('nordri.wipe', TRUE) = 'on' THEN
        RETURN NEW;
    END IF;
    IF NOT v_stop AND NOT (NEW.is_active AND
        (v_old - '{version,updated_at,starts_on}'::TEXT[])
        IS DISTINCT FROM (v_new - '{version,updated_at,starts_on}'::TEXT[])) THEN
        RETURN NEW;
    END IF;
    v_today := pg_catalog.timezone(COALESCE(
        (SELECT p.time_zone_id FROM public.user_preferences p WHERE p.owner_id = NEW.owner_id),
        'America/Sao_Paulo'), pg_catalog.clock_timestamp())::DATE;

    FOR v_row IN EXECUTE pg_catalog.format(
        'SELECT e.id, e.scheduled_for_date, pg_catalog.to_jsonb(e) AS data FROM public.%1$I e
         WHERE e.owner_id = $1 AND e.recurrence_template_id = $2 AND e.scheduled_for_date > $3
           AND e.scheduled_for_date > (SELECT pg_catalog.min(f.scheduled_for_date) FROM public.%1$I f
               WHERE f.owner_id = $1 AND f.recurrence_template_id = $2)
         FOR UPDATE OF e', v_table)
        USING NEW.owner_id, NEW.id, v_today
    LOOP
        -- Intocada: pendente e igual ao modelo antigo.
        CONTINUE WHEN (v_row.data ->> 'amount_centavos') IS DISTINCT FROM (v_old ->> 'default_amount_centavos');
        IF v_table = 'investment_allocations' THEN
            CONTINUE WHEN v_row.data ->> 'cancelled_at' IS NOT NULL
                OR (v_row.data ->> 'allocated_on')::DATE <> v_row.scheduled_for_date;
        ELSE
            CONTINUE WHEN v_row.data ->> 'status' <> 'pending'
                OR (v_row.data ->> 'description') IS DISTINCT FROM (v_old ->> 'description')
                OR (v_row.data ->> 'category_id') IS DISTINCT FROM (v_old ->> 'category_id')
                OR (v_row.data ->> 'subcategory_id') IS DISTINCT FROM (v_old ->> 'subcategory_id');
            CONTINUE WHEN v_table = 'expense_entries'
                AND ((v_row.data ->> 'competence_on')::DATE <> v_row.scheduled_for_date
                    OR (v_row.data ->> 'due_on')::DATE IS DISTINCT FROM v_row.scheduled_for_date);
        END IF;

        IF v_stop THEN
            EXECUTE pg_catalog.format(
                'UPDATE public.%I e SET %s, version = e.version + 1, updated_at = pg_catalog.clock_timestamp()
                 WHERE e.owner_id = $1 AND e.id = $2 RETURNING pg_catalog.to_jsonb(e)',
                v_table, CASE WHEN v_table = 'investment_allocations'
                    THEN 'cancelled_at = pg_catalog.clock_timestamp()'
                    ELSE 'status = ''cancelled''' END)
                INTO v_after USING NEW.owner_id, v_row.id;
        ELSE
            v_date := v_row.scheduled_for_date;
            IF (v_new ->> 'monthly_reference_day') IS DISTINCT FROM (v_old ->> 'monthly_reference_day') THEN
                v_date := public.recurrence_monthly_date(
                    pg_catalog.date_trunc('month', v_date)::DATE,
                    (v_new ->> 'monthly_reference_day')::SMALLINT);
                -- Nunca cria data passada (D2).
                IF v_date <= v_today THEN v_date := v_row.scheduled_for_date; END IF;
            END IF;
            EXECUTE pg_catalog.format(
                'UPDATE public.%I e SET amount_centavos = $3, scheduled_for_date = $4, %s,
                    version = e.version + 1, updated_at = pg_catalog.clock_timestamp()
                 WHERE e.owner_id = $1 AND e.id = $2 RETURNING pg_catalog.to_jsonb(e)',
                v_table, CASE v_table
                    WHEN 'investment_allocations' THEN 'allocated_on = $4'
                    WHEN 'expense_entries' THEN
                        'description = $5, category_id = $6, subcategory_id = $7, competence_on = $4, due_on = $4'
                    ELSE 'description = $5, category_id = $6, subcategory_id = $7' END)
                INTO v_after USING NEW.owner_id, v_row.id,
                    (v_new ->> 'default_amount_centavos')::BIGINT, v_date,
                    v_new ->> 'description', (v_new ->> 'category_id')::UUID,
                    (v_new ->> 'subcategory_id')::UUID;
        END IF;
        INSERT INTO public.audit_events(owner_id, id, entity_type, entity_id, operation, actor_id,
            previous_values, new_values)
        VALUES (NEW.owner_id, pg_catalog.gen_random_uuid(), v_entity, v_row.id,
            CASE WHEN v_stop THEN 'cancel' ELSE 'update' END, NEW.owner_id, v_row.data, v_after);
    END LOOP;
    RETURN NEW;
END;
$function$;
ALTER FUNCTION public.propagate_recurrence_template_change() OWNER TO postgres;
REVOKE ALL ON FUNCTION public.propagate_recurrence_template_change() FROM PUBLIC, anon, authenticated;
CREATE TRIGGER income_templates_propagate
    AFTER UPDATE ON public.income_recurrence_templates
    FOR EACH ROW EXECUTE FUNCTION public.propagate_recurrence_template_change('income_entries', 'income_entry');
CREATE TRIGGER expense_templates_propagate
    AFTER UPDATE ON public.expense_recurrence_templates
    FOR EACH ROW EXECUTE FUNCTION public.propagate_recurrence_template_change('expense_entries', 'expense_entry');
CREATE TRIGGER investment_templates_propagate
    AFTER UPDATE ON public.investment_recurrence_templates
    FOR EACH ROW EXECUTE FUNCTION public.propagate_recurrence_template_change('investment_allocations', 'investment_allocation');

-- Apagar todos (RN056): não propaga e zera o horizonte.
ALTER FUNCTION public.wipe_entries_run(UUID, TIMESTAMPTZ, INTEGER) RENAME TO wipe_entries_run_core;
REVOKE ALL ON FUNCTION public.wipe_entries_run_core(UUID, TIMESTAMPTZ, INTEGER) FROM PUBLIC, anon, authenticated;

CREATE FUNCTION public.wipe_entries_run(p_operation_id UUID, p_as_of TIMESTAMPTZ, p_limit INTEGER)
RETURNS JSONB
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
    v_response JSONB;
BEGIN
    PERFORM pg_catalog.set_config('nordri.wipe', 'on', TRUE);
    v_response := public.wipe_entries_run_core(p_operation_id, p_as_of, p_limit);
    PERFORM pg_catalog.set_config('nordri.wipe', 'off', TRUE);
    IF v_response ->> 'status' <> 'blocked' THEN
        DELETE FROM public.recurrence_horizons h WHERE h.owner_id = auth.uid();
    END IF;
    RETURN v_response;
END;
$function$;
ALTER FUNCTION public.wipe_entries_run(UUID, TIMESTAMPTZ, INTEGER) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.wipe_entries_run(UUID, TIMESTAMPTZ, INTEGER) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.wipe_entries_run(UUID, TIMESTAMPTZ, INTEGER) TO authenticated;

COMMIT;

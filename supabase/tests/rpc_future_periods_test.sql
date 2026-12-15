-- RN057: gerar períodos futuros e propagar mudanças do modelo.
\set ON_ERROR_STOP on
BEGIN;
INSERT INTO auth.users (id) VALUES ('00000000-0000-0000-0000-0000000f0001');
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000f0001', TRUE);

DO $test$
DECLARE
    v_today DATE := pg_catalog.timezone('America/Sao_Paulo', now())::DATE;
    v_t UUID := 'f1000000-0000-0000-0000-000000000001';
    v_i UUID := 'f1000000-0000-0000-0000-000000000002';
    v_until DATE;
    v_start DATE := (date_trunc('month', now()) - INTERVAL '1 month')::DATE;
    r JSONB;
    n BIGINT;
    v_edited UUID;
BEGIN
    v_until := (date_trunc('month', v_today) + INTERVAL '4 months' - INTERVAL '1 day')::DATE;
    PERFORM public.apply_expense_recurrence_template_change('f2000000-0000-0000-0000-000000000001',
        'create', v_t, 0, jsonb_build_object('description','Aluguel','frequency','monthly',
        'starts_on',v_start,'monthly_reference_day',10,'value_mode','fixed','default_amount_centavos',1000));
    PERFORM public.apply_investment_recurrence_template_change('f2000000-0000-0000-0000-000000000002',
        'create', v_i, 0, jsonb_build_object('frequency','monthly','starts_on',v_start,
        'monthly_reference_day',10,'default_amount_centavos',500));
    PERFORM public.generate_due_recurrence_occurrences('f2000000-0000-0000-0000-000000000003');
    SELECT count(*) INTO n FROM public.expense_entries WHERE recurrence_template_id=v_t AND scheduled_for_date > v_today;
    IF n <> 0 THEN RAISE EXCEPTION 'future generated without authorization'; END IF;

    r := public.generate_recurrence_until('f2000000-0000-0000-0000-000000000004', v_until);
    SELECT count(*) INTO n FROM public.expense_entries WHERE recurrence_template_id=v_t AND scheduled_for_date > v_today;
    IF n < 3 THEN RAISE EXCEPTION 'expected future occurrences, found % (%)', n, r; END IF;

    -- Uma futura editada à mão não muda.
    SELECT id INTO v_edited FROM public.expense_entries WHERE recurrence_template_id=v_t
        AND scheduled_for_date > v_today ORDER BY scheduled_for_date LIMIT 1;
    UPDATE public.expense_entries SET amount_centavos = 1234, version = version + 1 WHERE id = v_edited;

    PERFORM public.apply_expense_recurrence_template_change('f2000000-0000-0000-0000-000000000005',
        'update', v_t, 1, jsonb_build_object('default_amount_centavos', 2000, 'monthly_reference_day', 20));
    IF EXISTS (SELECT 1 FROM public.expense_entries WHERE recurrence_template_id=v_t
        AND scheduled_for_date > v_today AND id <> v_edited
        AND (amount_centavos <> 2000 OR extract(day FROM scheduled_for_date) <> 20
             OR competence_on <> scheduled_for_date OR due_on <> scheduled_for_date)) THEN
        RAISE EXCEPTION 'untouched future occurrences were not updated';
    END IF;
    IF (SELECT amount_centavos FROM public.expense_entries WHERE id=v_edited) <> 1234 THEN
        RAISE EXCEPTION 'edited occurrence changed';
    END IF;
    IF EXISTS (SELECT 1 FROM public.expense_entries WHERE recurrence_template_id=v_t
        AND scheduled_for_date <= v_today AND amount_centavos <> 1000) THEN
        RAISE EXCEPTION 'past occurrence changed';
    END IF;

    PERFORM public.apply_expense_recurrence_template_change('f2000000-0000-0000-0000-000000000006',
        'deactivate', v_t, 2, NULL);
    PERFORM public.apply_investment_recurrence_template_change('f2000000-0000-0000-0000-000000000007',
        'deactivate', v_i, 1, NULL);
    IF EXISTS (SELECT 1 FROM public.expense_entries WHERE recurrence_template_id=v_t
        AND scheduled_for_date > v_today AND id <> v_edited AND status <> 'cancelled')
       OR EXISTS (SELECT 1 FROM public.investment_allocations WHERE recurrence_template_id=v_i
        AND scheduled_for_date > v_today AND cancelled_at IS NULL) THEN
        RAISE EXCEPTION 'stopping did not cancel future occurrences';
    END IF;
    IF EXISTS (SELECT 1 FROM public.investment_allocations WHERE recurrence_template_id=v_i
        AND scheduled_for_date <= v_today AND cancelled_at IS NOT NULL) THEN
        RAISE EXCEPTION 'stopping cancelled past occurrences';
    END IF;

    r := public.wipe_entries_run('f2000000-0000-0000-0000-000000000008', now(), 1000);
    IF r ->> 'status' <> 'done' OR EXISTS (SELECT 1 FROM public.recurrence_horizons) THEN
        RAISE EXCEPTION 'wipe did not reset the horizon: %', r;
    END IF;
END;
$test$;

\echo PASS: future periods horizon and template propagation.
ROLLBACK;

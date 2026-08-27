-- GreenLedger initial migration companion v1.0
--
-- IMPORTANT: this file is not a standalone migration. Generate the initial
-- Prisma migration with `prisma migrate dev --create-only`, review it, and
-- append this file to that migration's migration.sql before execution.
-- The companion assumes the Prisma-generated enums, tables, foreign keys and
-- indexes already exist in the private `greenledger` schema.

SET lock_timeout = '10s';
SET statement_timeout = '5min';
SET search_path = pg_catalog, greenledger;

-- ---------------------------------------------------------------------------
-- 1. Row-local checks
-- ---------------------------------------------------------------------------

ALTER TABLE greenledger.app_users
  ADD CONSTRAINT ck_app_users_identity_state CHECK (
    (
      status = 'ACTIVE'
      AND auth_subject IS NOT NULL
      AND email IS NOT NULL
      AND email_normalised IS NOT NULL
      AND anonymised_at IS NULL
    )
    OR
    (
      status = 'ANONYMISED'
      AND auth_subject IS NULL
      AND email IS NULL
      AND email_normalised IS NULL
      AND display_name IS NULL
      AND anonymised_at IS NOT NULL
    )
  ),
  ADD CONSTRAINT ck_app_users_version CHECK (version >= 1);

ALTER TABLE greenledger.organisations
  ADD CONSTRAINT ck_organisations_live_identity CHECK (
    (
      status IN ('ACTIVE', 'CLOSURE_PENDING')
      AND NULLIF(BTRIM(name), '') IS NOT NULL
      AND NULLIF(BTRIM(timezone), '') IS NOT NULL
    )
    OR
    (
      status IN ('LIVE_DATA_DELETED', 'FULLY_EXPIRED')
      AND name IS NULL
      AND timezone IS NULL
    )
  ),
  ADD CONSTRAINT ck_organisations_version CHECK (version >= 1);

ALTER TABLE greenledger.memberships
  ADD CONSTRAINT ck_memberships_revocation CHECK (
    status <> 'REVOKED'
    OR (
      revoked_at IS NOT NULL
      AND NULLIF(BTRIM(revocation_reason), '') IS NOT NULL
    )
  ),
  ADD CONSTRAINT ck_memberships_reactivation_pair CHECK (
    (reactivated_at IS NULL) = (reactivated_by_membership_id IS NULL)
  ),
  ADD CONSTRAINT ck_memberships_version CHECK (version >= 1);

ALTER TABLE greenledger.invitations
  ADD CONSTRAINT ck_invitations_expiry CHECK (expires_at > created_at),
  ADD CONSTRAINT ck_invitations_state CHECK (
    (
      status = 'PENDING'
      AND accepted_user_id IS NULL
      AND accepted_membership_id IS NULL
      AND accepted_at IS NULL
      AND revoked_by_membership_id IS NULL
      AND revoked_at IS NULL
    )
    OR
    (
      status = 'ACCEPTED'
      AND accepted_user_id IS NOT NULL
      AND accepted_membership_id IS NOT NULL
      AND accepted_at IS NOT NULL
      AND revoked_by_membership_id IS NULL
      AND revoked_at IS NULL
    )
    OR
    (
      status = 'REVOKED'
      AND revoked_by_membership_id IS NOT NULL
      AND revoked_at IS NOT NULL
      AND accepted_user_id IS NULL
      AND accepted_membership_id IS NULL
      AND accepted_at IS NULL
    )
    OR
    (
      status = 'EXPIRED'
      AND accepted_user_id IS NULL
      AND accepted_membership_id IS NULL
      AND accepted_at IS NULL
      AND revoked_by_membership_id IS NULL
      AND revoked_at IS NULL
    )
  ),
  ADD CONSTRAINT ck_invitations_version CHECK (version >= 1);

ALTER TABLE greenledger.business_profiles
  ADD CONSTRAINT ck_business_profiles_employee_count CHECK (
    employee_count IS NULL OR employee_count >= 0
  ),
  ADD CONSTRAINT ck_business_profiles_version CHECK (version >= 1);

ALTER TABLE greenledger.organisation_settings
  ADD CONSTRAINT ck_organisation_settings_ai_enablement CHECK (
    (
      ai_enabled
      AND ai_disclosure_version IS NOT NULL
      AND provider_review_version IS NOT NULL
      AND ai_enabled_at IS NOT NULL
      AND ai_enabled_by_membership_id IS NOT NULL
    )
    OR NOT ai_enabled
  ),
  ADD CONSTRAINT ck_organisation_settings_enable_pair CHECK (
    (ai_enabled_at IS NULL) = (ai_enabled_by_membership_id IS NULL)
  ),
  ADD CONSTRAINT ck_organisation_settings_disable_pair CHECK (
    (ai_disabled_at IS NULL) = (ai_disabled_by_membership_id IS NULL)
  ),
  ADD CONSTRAINT ck_organisation_settings_version CHECK (version >= 1);

ALTER TABLE greenledger.energy_records
  ADD CONSTRAINT ck_energy_records_period CHECK (
    billing_end_date >= billing_start_date
  ),
  ADD CONSTRAINT ck_energy_records_values CHECK (
    (
      record_kind = 'STANDARD_BILL'
      AND consumption_kwh >= 0
      AND final_amount_gbp >= 0
    )
    OR
    (
      record_kind = 'CREDIT_ADJUSTMENT'
      AND consumption_kwh = 0
      AND final_amount_gbp < 0
      AND NULLIF(BTRIM(adjustment_explanation), '') IS NOT NULL
    )
  ),
  ADD CONSTRAINT ck_energy_records_source_check CHECK (
    (
      source_check_status = 'UNCHECKED'
      AND source_checked_at IS NULL
      AND source_checked_by_membership_id IS NULL
    )
    OR
    (
      source_check_status = 'CHECKED'
      AND NULLIF(BTRIM(source_reference), '') IS NOT NULL
      AND source_checked_at IS NOT NULL
      AND source_checked_by_membership_id IS NOT NULL
    )
  ),
  ADD CONSTRAINT ck_energy_records_reconciliation CHECK (
    (
      cost_reconciliation_status = 'UNRECONCILED'
      AND cost_reconciled_at IS NULL
      AND cost_reconciled_by_membership_id IS NULL
    )
    OR
    (
      cost_reconciliation_status = 'RECONCILED'
      AND cost_reconciled_at IS NOT NULL
      AND cost_reconciled_by_membership_id IS NOT NULL
    )
  ),
  ADD CONSTRAINT ck_energy_records_soft_delete CHECK (
    (
      lifecycle_status = 'SOFT_DELETED'
      AND pre_delete_lifecycle_status IN ('ACTIVE', 'SUPERSEDED')
      AND deleted_at IS NOT NULL
      AND deleted_by_membership_id IS NOT NULL
      AND purge_after = deleted_at + INTERVAL '90 days'
    )
    OR
    (
      lifecycle_status <> 'SOFT_DELETED'
      AND pre_delete_lifecycle_status IS NULL
      AND deleted_at IS NULL
      AND deleted_by_membership_id IS NULL
      AND purge_after IS NULL
    )
  ),
  ADD CONSTRAINT ck_energy_records_restore_pair CHECK (
    (restored_at IS NULL) = (restored_by_membership_id IS NULL)
  ),
  ADD CONSTRAINT ck_energy_records_versions CHECK (
    version >= 1 AND current_source_revision_number >= 1
  );

ALTER TABLE greenledger.cost_breakdowns
  ADD CONSTRAINT ck_cost_breakdowns_nonnegative_charges CHECK (
    (consumption_charge_gbp IS NULL OR consumption_charge_gbp >= 0)
    AND (standing_charge_gbp IS NULL OR standing_charge_gbp >= 0)
    AND (vat_gbp IS NULL OR vat_gbp >= 0)
    AND (levies_gbp IS NULL OR levies_gbp >= 0)
  ),
  ADD CONSTRAINT ck_cost_breakdowns_version CHECK (version >= 1);

ALTER TABLE greenledger.energy_record_revisions
  ADD CONSTRAINT ck_energy_record_revisions_period CHECK (
    billing_end_date >= billing_start_date
  ),
  ADD CONSTRAINT ck_energy_record_revisions_values CHECK (
    (
      record_kind = 'STANDARD_BILL'
      AND consumption_kwh >= 0
      AND final_amount_gbp >= 0
    )
    OR
    (
      record_kind = 'CREDIT_ADJUSTMENT'
      AND consumption_kwh = 0
      AND final_amount_gbp < 0
      AND NULLIF(BTRIM(adjustment_explanation), '') IS NOT NULL
    )
  ),
  ADD CONSTRAINT ck_energy_record_revisions_number CHECK (revision_number >= 1);

ALTER TABLE greenledger.energy_record_relationships
  ADD CONSTRAINT ck_energy_record_relationships_not_self CHECK (
    source_record_id <> target_record_id
  );

ALTER TABLE greenledger.calculation_runs
  ADD CONSTRAINT ck_calculation_runs_numbers CHECK (
    source_revision_number >= 1 AND run_number >= 1
  ),
  ADD CONSTRAINT ck_calculation_runs_state CHECK (
    (
      status = 'PENDING'
      AND started_at IS NULL
      AND completed_at IS NULL
      AND blocked_reason_code IS NULL
      AND failure_code IS NULL
    )
    OR
    (
      status = 'RUNNING'
      AND started_at IS NOT NULL
      AND completed_at IS NULL
      AND blocked_reason_code IS NULL
      AND failure_code IS NULL
    )
    OR
    (
      status = 'SUCCEEDED'
      AND completed_at IS NOT NULL
      AND blocked_reason_code IS NULL
      AND failure_code IS NULL
    )
    OR
    (
      status = 'BLOCKED'
      AND completed_at IS NOT NULL
      AND NULLIF(BTRIM(blocked_reason_code), '') IS NOT NULL
      AND failure_code IS NULL
    )
    OR
    (
      status = 'FAILED'
      AND completed_at IS NOT NULL
      AND NULLIF(BTRIM(failure_code), '') IS NOT NULL
      AND blocked_reason_code IS NULL
    )
  );

ALTER TABLE greenledger.calendar_allocations
  ADD CONSTRAINT ck_calendar_allocations_dates CHECK (
    segment_end_date >= segment_start_date
    AND analysis_month = DATE_TRUNC('month', analysis_month)::date
    AND segment_start_date >= analysis_month
    AND segment_end_date < (analysis_month + INTERVAL '1 month')::date
    AND covered_days = segment_end_date - segment_start_date + 1
    AND covered_days > 0
    AND billing_days >= covered_days
  ),
  ADD CONSTRAINT ck_calendar_allocations_activity CHECK (allocated_kwh >= 0);

ALTER TABLE greenledger.emission_factor_datasets
  ADD CONSTRAINT ck_factor_datasets_year CHECK (publication_year >= 1990),
  ADD CONSTRAINT ck_factor_datasets_review CHECK (
    status = 'DRAFT'
    OR (
      reviewed_by_identifier IS NOT NULL
      AND reviewed_at IS NOT NULL
      AND activated_at IS NOT NULL
    )
  );

ALTER TABLE greenledger.emission_factors
  ADD CONSTRAINT ck_emission_factors_values CHECK (
    factor_year >= 1990 AND factor_value > 0
  ),
  ADD CONSTRAINT ck_emission_factors_scope CHECK (
    (
      energy_type = 'NATURAL_GAS'
      AND scope = 'SCOPE_1'
      AND calorific_basis = 'GROSS_CV'
    )
    OR
    (
      energy_type = 'ELECTRICITY'
      AND scope = 'SCOPE_2'
      AND calorific_basis = 'NOT_APPLICABLE'
    )
  );

ALTER TABLE greenledger.emission_calculations
  ADD CONSTRAINT ck_emission_calculations_values CHECK (
    factor_value > 0
    AND activity_kwh >= 0
    AND emissions_kgco2e >= 0
    AND emissions_kgco2e = ROUND(activity_kwh * factor_value, 6)
  ),
  ADD CONSTRAINT ck_emission_calculations_scope CHECK (
    (scope = 'SCOPE_1' AND calorific_basis = 'GROSS_CV')
    OR (scope = 'SCOPE_2' AND calorific_basis = 'NOT_APPLICABLE')
  );

ALTER TABLE greenledger.baselines
  ADD CONSTRAINT ck_baselines_period CHECK (period_end >= period_start),
  ADD CONSTRAINT ck_baselines_activation CHECK (
    (
      status IN ('NOT_READY', 'READY', 'CHANGE_PROPOSED')
      AND activated_at IS NULL
      AND activated_by_membership_id IS NULL
    )
    OR
    (
      status IN ('ACTIVE_LOCKED', 'SUPERSEDED')
      AND activated_at IS NOT NULL
      AND activated_by_membership_id IS NOT NULL
    )
  ),
  ADD CONSTRAINT ck_baselines_not_self_superseding CHECK (
    supersedes_baseline_id IS NULL OR supersedes_baseline_id <> id
  );

ALTER TABLE greenledger.temporary_import_uploads
  ADD CONSTRAINT ck_temporary_imports_limits CHECK (
    expires_at > created_at
    AND expires_at <= created_at + INTERVAL '24 hours'
    AND (file_size_bytes IS NULL OR file_size_bytes BETWEEN 1 AND 2097152)
    AND (total_row_count IS NULL OR total_row_count BETWEEN 0 AND 2000)
    AND valid_count >= 0
    AND invalid_count >= 0
    AND confirmed_duplicate_count >= 0
    AND probable_duplicate_count >= 0
    AND overlap_count >= 0
    AND version >= 1
  ),
  ADD CONSTRAINT ck_temporary_imports_commit CHECK (
    status <> 'COMMITTED'
    OR (committed_batch_id IS NOT NULL AND committed_at IS NOT NULL)
  );

ALTER TABLE greenledger.import_row_results
  ADD CONSTRAINT ck_import_row_results_number CHECK (row_number >= 1);

ALTER TABLE greenledger.import_batches
  ADD CONSTRAINT ck_import_batches_counts CHECK (
    valid_count >= 0
    AND invalid_count >= 0
    AND confirmed_duplicate_count >= 0
    AND probable_duplicate_count >= 0
    AND overlap_count >= 0
  );

ALTER TABLE greenledger.usage_anomalies
  ADD CONSTRAINT ck_usage_anomalies_period CHECK (period_end >= period_start),
  ADD CONSTRAINT ck_usage_anomalies_values CHECK (
    current_kwh >= 0
    AND comparison_kwh >= 0
    AND current_covered_days > 0
    AND comparison_covered_days > 0
    AND threshold_percent > 0
    AND (
      (direction = 'HIGH' AND difference_percent >= threshold_percent)
      OR (direction = 'LOW' AND difference_percent <= -threshold_percent)
    )
  ),
  ADD CONSTRAINT ck_usage_anomalies_status_change CHECK (
    status = 'OPEN'
    OR (
      status_changed_at IS NOT NULL
      AND NULLIF(BTRIM(status_reason), '') IS NOT NULL
    )
  ),
  ADD CONSTRAINT ck_usage_anomalies_not_self_superseding CHECK (
    supersedes_anomaly_id IS NULL OR supersedes_anomaly_id <> id
  );

ALTER TABLE greenledger.investigation_notes
  ADD CONSTRAINT ck_investigation_notes_text CHECK (
    NULLIF(BTRIM(note_text), '') IS NOT NULL
  ),
  ADD CONSTRAINT ck_investigation_notes_not_self_correcting CHECK (
    supersedes_note_id IS NULL OR supersedes_note_id <> id
  );

ALTER TABLE greenledger.recommendation_sets
  ADD CONSTRAINT ck_recommendation_sets_period CHECK (period_end >= period_start),
  ADD CONSTRAINT ck_recommendation_sets_status CHECK (
    (status = 'ACTIVE' AND superseded_at IS NULL)
    OR (status = 'SUPERSEDED' AND superseded_at IS NOT NULL)
  );

ALTER TABLE greenledger.ai_enhancement_requests
  ADD CONSTRAINT ck_ai_requests_tokens CHECK (
    (input_tokens IS NULL OR input_tokens >= 0)
    AND (output_tokens IS NULL OR output_tokens >= 0)
  ),
  ADD CONSTRAINT ck_ai_requests_state CHECK (
    (
      status = 'REQUESTED'
      AND started_at IS NULL
      AND completed_at IS NULL
      AND validated_output IS NULL
      AND failure_code IS NULL
    )
    OR
    (
      status = 'PROCESSING'
      AND started_at IS NOT NULL
      AND completed_at IS NULL
      AND validated_output IS NULL
      AND failure_code IS NULL
    )
    OR
    (
      status = 'AVAILABLE'
      AND completed_at IS NOT NULL
      AND validated_output IS NOT NULL
      AND failure_code IS NULL
    )
    OR
    (
      status IN ('FAILED', 'REJECTED')
      AND completed_at IS NOT NULL
      AND validated_output IS NULL
      AND NULLIF(BTRIM(failure_code), '') IS NOT NULL
    )
  );

ALTER TABLE greenledger.recommendation_enhancements
  ADD CONSTRAINT ck_recommendation_enhancements_decision CHECK (
    (
      status = 'AVAILABLE'
      AND accepted_by_membership_id IS NULL
      AND accepted_at IS NULL
      AND dismissed_by_membership_id IS NULL
      AND dismissed_at IS NULL
    )
    OR
    (
      status = 'ACCEPTED'
      AND accepted_by_membership_id IS NOT NULL
      AND accepted_at IS NOT NULL
      AND dismissed_by_membership_id IS NULL
      AND dismissed_at IS NULL
    )
    OR
    (
      status = 'DISMISSED'
      AND dismissed_by_membership_id IS NOT NULL
      AND dismissed_at IS NOT NULL
      AND accepted_by_membership_id IS NULL
      AND accepted_at IS NULL
    )
  );

ALTER TABLE greenledger.report_snapshots
  ADD CONSTRAINT ck_report_snapshots_period CHECK (period_end >= period_start),
  ADD CONSTRAINT ck_report_snapshots_preview_expiry CHECK (
    preview_expires_at > created_at
    AND preview_expires_at <= created_at + INTERVAL '24 hours'
  );

ALTER TABLE greenledger.report_exports
  ADD CONSTRAINT ck_report_exports_attempts CHECK (
    attempt_count >= 0 AND (file_size_bytes IS NULL OR file_size_bytes >= 0)
  ),
  ADD CONSTRAINT ck_report_exports_success CHECK (
    status <> 'SUCCEEDED'
    OR (
      filename IS NOT NULL
      AND content_type IS NOT NULL
      AND storage_object_key IS NOT NULL
      AND file_checksum IS NOT NULL
      AND file_size_bytes IS NOT NULL
      AND completed_at IS NOT NULL
      AND expires_at > completed_at
      AND expires_at <= completed_at + INTERVAL '7 days'
    )
  ),
  ADD CONSTRAINT ck_report_exports_failure CHECK (
    status <> 'FAILED'
    OR (
      completed_at IS NOT NULL
      AND safe_failure_code IS NOT NULL
      AND storage_object_key IS NULL
    )
  );

ALTER TABLE greenledger.organisation_data_exports
  ADD CONSTRAINT ck_organisation_data_exports_attempts CHECK (
    attempt_count >= 0 AND (file_size_bytes IS NULL OR file_size_bytes >= 0)
  ),
  ADD CONSTRAINT ck_organisation_data_exports_scope CHECK (
    (export_scope = 'STANDARD' AND closure_id IS NULL)
    OR (export_scope = 'FINAL_BEFORE_CLOSURE' AND closure_id IS NOT NULL)
  ),
  ADD CONSTRAINT ck_organisation_data_exports_success CHECK (
    status <> 'SUCCEEDED'
    OR (
      filename IS NOT NULL
      AND storage_object_key IS NOT NULL
      AND file_checksum IS NOT NULL
      AND file_size_bytes IS NOT NULL
      AND completed_at IS NOT NULL
      AND expires_at > completed_at
      AND expires_at <= completed_at + INTERVAL '7 days'
    )
  );

ALTER TABLE greenledger.audit_events
  ADD CONSTRAINT ck_audit_events_actor CHECK (
    NULLIF(BTRIM(actor_identifier_snapshot), '') IS NOT NULL
    AND (
      actor_type = 'USER'
      OR (actor_type = 'SYSTEM' AND actor_membership_id IS NULL)
    )
  );

ALTER TABLE greenledger.organisation_closures
  ADD CONSTRAINT ck_organisation_closures_confirmation CHECK (
    internal_approval_confirmed
    AND identity_reconfirmed_at <= requested_at
    AND identity_reconfirmed_at >= requested_at - INTERVAL '10 minutes'
    AND recoverable_until = requested_at + INTERVAL '30 days'
  ),
  ADD CONSTRAINT ck_organisation_closures_reactivation CHECK (
    (reactivated_at IS NULL) = (reactivated_by_membership_id IS NULL)
  ),
  ADD CONSTRAINT ck_organisation_closures_exception CHECK (
    (
      exception_scope IS NULL
      AND exception_reason IS NULL
      AND exception_approved_at IS NULL
      AND exception_expires_at IS NULL
    )
    OR
    (
      exception_scope IS NOT NULL
      AND NULLIF(BTRIM(exception_reason), '') IS NOT NULL
      AND exception_approved_at IS NOT NULL
      AND exception_expires_at > exception_approved_at
    )
  ),
  ADD CONSTRAINT ck_organisation_closures_exception_status CHECK (
    status <> 'EXCEPTION_ACTIVE'
    OR (
      exception_scope IS NOT NULL
      AND exception_approved_at IS NOT NULL
      AND exception_expires_at IS NOT NULL
      AND exception_cleared_at IS NULL
    )
  ),
  ADD CONSTRAINT ck_organisation_closures_backup_window CHECK (
    backups_expire_by IS NULL
    OR live_data_deleted_at IS NULL
    OR backups_expire_by <= live_data_deleted_at + INTERVAL '35 days'
    OR (
      exception_scope = 'BACKUP_EXPIRY'
      AND exception_expires_at IS NOT NULL
    )
  ),
  ADD CONSTRAINT ck_organisation_closures_version CHECK (version >= 1);

ALTER TABLE greenledger.scheduled_job_runs
  ADD CONSTRAINT ck_scheduled_job_runs_counts CHECK (
    attempt_number >= 1
    AND processed_count >= 0
    AND succeeded_count >= 0
    AND skipped_count >= 0
    AND failed_count >= 0
    AND processed_count = succeeded_count + skipped_count + failed_count
  ),
  ADD CONSTRAINT ck_scheduled_job_runs_timing CHECK (
    heartbeat_at >= started_at
    AND (
      (status = 'RUNNING' AND finished_at IS NULL)
      OR (status <> 'RUNNING' AND finished_at IS NOT NULL)
    )
  );

ALTER TABLE greenledger.rate_limit_buckets
  ADD CONSTRAINT ck_rate_limit_buckets_window CHECK (
    request_count >= 0
    AND window_ends_at > window_started_at
    AND expires_at >= window_ends_at
  ),
  ADD CONSTRAINT ck_rate_limit_buckets_scope CHECK (
    (
      scope_type = 'USER'
      AND operation IN (
        'CSV_VALIDATION',
        'REPORT_GENERATION',
        'CLOSURE_CONFIRMATION',
        'AI_ENHANCEMENT'
      )
    )
    OR
    (
      scope_type = 'ORGANISATION'
      AND operation IN (
        'ORGANISATION_DATA_EXPORT',
        'INVITATION',
        'AI_ENHANCEMENT'
      )
    )
  );

-- ---------------------------------------------------------------------------
-- 2. Same-organisation actor assertions
-- ---------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION greenledger.assert_membership_same_organisation()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, greenledger
AS $$
DECLARE
  membership_id uuid;
  row_organisation_id uuid;
BEGIN
  row_organisation_id := (TO_JSONB(NEW) ->> 'organisation_id')::uuid;
  membership_id := NULLIF(TO_JSONB(NEW) ->> TG_ARGV[0], '')::uuid;

  IF membership_id IS NULL THEN
    RETURN NEW;
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM greenledger.memberships AS membership
    WHERE membership.id = membership_id
      AND membership.organisation_id = row_organisation_id
  ) THEN
    RAISE EXCEPTION USING
      ERRCODE = '23514',
      MESSAGE = FORMAT('membership in %s must belong to the same organisation', TG_ARGV[0]);
  END IF;

  RETURN NEW;
END;
$$;

DO $$
DECLARE
  actor_reference record;
  trigger_name text;
BEGIN
  FOR actor_reference IN
    SELECT *
    FROM (VALUES
      ('memberships', 'revoked_by_membership_id'),
      ('memberships', 'reactivated_by_membership_id'),
      ('invitations', 'invited_by_membership_id'),
      ('invitations', 'accepted_membership_id'),
      ('invitations', 'revoked_by_membership_id'),
      ('business_profiles', 'updated_by_membership_id'),
      ('organisation_settings', 'ai_enabled_by_membership_id'),
      ('organisation_settings', 'ai_disabled_by_membership_id'),
      ('energy_records', 'created_by_membership_id'),
      ('energy_records', 'updated_by_membership_id'),
      ('energy_records', 'source_checked_by_membership_id'),
      ('energy_records', 'cost_reconciled_by_membership_id'),
      ('energy_records', 'deleted_by_membership_id'),
      ('energy_records', 'restored_by_membership_id'),
      ('energy_record_revisions', 'created_by_membership_id'),
      ('energy_record_relationships', 'created_by_membership_id'),
      ('calculation_runs', 'requested_by_membership_id'),
      ('baselines', 'activated_by_membership_id'),
      ('temporary_import_uploads', 'uploaded_by_membership_id'),
      ('import_batches', 'committed_by_membership_id'),
      ('usage_anomalies', 'status_changed_by_membership_id'),
      ('investigation_notes', 'author_membership_id'),
      ('ai_enhancement_requests', 'requested_by_membership_id'),
      ('recommendation_enhancements', 'accepted_by_membership_id'),
      ('recommendation_enhancements', 'dismissed_by_membership_id'),
      ('report_snapshots', 'created_by_membership_id'),
      ('report_exports', 'requested_by_membership_id'),
      ('audit_events', 'actor_membership_id'),
      ('organisation_data_exports', 'requested_by_membership_id'),
      ('organisation_closures', 'requested_by_membership_id'),
      ('organisation_closures', 'reactivated_by_membership_id')
    ) AS references_to_check(table_name, column_name)
  LOOP
    trigger_name := 'trg_same_org_' || SUBSTRING(
      MD5(actor_reference.table_name || '.' || actor_reference.column_name),
      1,
      16
    );

    EXECUTE FORMAT(
      'CREATE TRIGGER %I BEFORE INSERT OR UPDATE ON greenledger.%I '
      || 'FOR EACH ROW EXECUTE FUNCTION greenledger.assert_membership_same_organisation(%L)',
      trigger_name,
      actor_reference.table_name,
      actor_reference.column_name
    );
  END LOOP;
END;
$$;

-- ---------------------------------------------------------------------------
-- 3. Cross-row and deferred business invariants
-- ---------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION greenledger.assert_active_operations_manager()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, greenledger
AS $$
DECLARE
  affected_organisation_id uuid;
  organisation_status greenledger.organisation_status;
BEGIN
  IF TG_TABLE_NAME = 'organisations' THEN
    affected_organisation_id := COALESCE(NEW.id, OLD.id);
  ELSE
    affected_organisation_id := COALESCE(NEW.organisation_id, OLD.organisation_id);
  END IF;

  SELECT status
  INTO organisation_status
  FROM greenledger.organisations
  WHERE id = affected_organisation_id;

  IF NOT FOUND OR organisation_status NOT IN ('ACTIVE', 'CLOSURE_PENDING') THEN
    RETURN NULL;
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM greenledger.memberships
    WHERE organisation_id = affected_organisation_id
      AND status = 'ACTIVE'
      AND role = 'OPERATIONS_MANAGER'
  ) THEN
    RAISE EXCEPTION USING
      ERRCODE = '23514',
      MESSAGE = 'an active or closure-pending organisation requires an active operations manager';
  END IF;

  RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER trg_memberships_active_operations_manager
AFTER INSERT OR UPDATE OR DELETE ON greenledger.memberships
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION greenledger.assert_active_operations_manager();

CREATE CONSTRAINT TRIGGER trg_organisations_active_operations_manager
AFTER INSERT OR UPDATE ON greenledger.organisations
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION greenledger.assert_active_operations_manager();

CREATE OR REPLACE FUNCTION greenledger.assert_energy_relationship()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, greenledger
AS $$
DECLARE
  source_kind greenledger.energy_record_kind;
  source_type greenledger.energy_type;
  target_type greenledger.energy_type;
BEGIN
  IF NEW.source_record_id = NEW.target_record_id THEN
    RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'an energy record cannot relate to itself';
  END IF;

  SELECT record_kind, energy_type
  INTO source_kind, source_type
  FROM greenledger.energy_records
  WHERE organisation_id = NEW.organisation_id
    AND id = NEW.source_record_id;

  SELECT energy_type
  INTO target_type
  FROM greenledger.energy_records
  WHERE organisation_id = NEW.organisation_id
    AND id = NEW.target_record_id;

  IF NEW.relationship_type = 'ADJUSTS' AND source_kind <> 'CREDIT_ADJUSTMENT' THEN
    RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'only a credit adjustment may be the source of ADJUSTS';
  END IF;

  IF source_type <> target_type THEN
    RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'related energy records must use the same energy type';
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_energy_relationships_validate
BEFORE INSERT OR UPDATE ON greenledger.energy_record_relationships
FOR EACH ROW EXECUTE FUNCTION greenledger.assert_energy_relationship();

CREATE OR REPLACE FUNCTION greenledger.assert_credit_adjustment_link()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, greenledger
AS $$
DECLARE
  affected_record_id uuid;
  record_row greenledger.energy_records%ROWTYPE;
  adjustment_count integer;
BEGIN
  IF TG_TABLE_NAME = 'energy_records' THEN
    affected_record_id := COALESCE(NEW.id, OLD.id);
  ELSE
    affected_record_id := COALESCE(NEW.source_record_id, OLD.source_record_id);
  END IF;

  SELECT *
  INTO record_row
  FROM greenledger.energy_records
  WHERE id = affected_record_id;

  IF NOT FOUND OR record_row.record_kind <> 'CREDIT_ADJUSTMENT'
    OR record_row.lifecycle_status <> 'ACTIVE' THEN
    RETURN NULL;
  END IF;

  SELECT COUNT(*)
  INTO adjustment_count
  FROM greenledger.energy_record_relationships
  WHERE organisation_id = record_row.organisation_id
    AND source_record_id = record_row.id
    AND relationship_type = 'ADJUSTS';

  IF adjustment_count <> 1 THEN
    RAISE EXCEPTION USING
      ERRCODE = '23514',
      MESSAGE = 'an active credit adjustment requires exactly one ADJUSTS relationship';
  END IF;

  RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER trg_energy_records_credit_link
AFTER INSERT OR UPDATE ON greenledger.energy_records
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION greenledger.assert_credit_adjustment_link();

CREATE CONSTRAINT TRIGGER trg_energy_relationships_credit_link
AFTER INSERT OR UPDATE OR DELETE ON greenledger.energy_record_relationships
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION greenledger.assert_credit_adjustment_link();

CREATE OR REPLACE FUNCTION greenledger.assert_current_source_revision()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, greenledger
AS $$
DECLARE
  affected_record_id uuid;
  record_row greenledger.energy_records%ROWTYPE;
BEGIN
  affected_record_id := CASE
    WHEN TG_TABLE_NAME = 'energy_records' THEN COALESCE(NEW.id, OLD.id)
    ELSE COALESCE(NEW.energy_record_id, OLD.energy_record_id)
  END;

  SELECT *
  INTO record_row
  FROM greenledger.energy_records
  WHERE id = affected_record_id;

  IF NOT FOUND THEN
    RETURN NULL;
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM greenledger.energy_record_revisions
    WHERE organisation_id = record_row.organisation_id
      AND energy_record_id = record_row.id
      AND revision_number = record_row.current_source_revision_number
  ) THEN
    RAISE EXCEPTION USING
      ERRCODE = '23514',
      MESSAGE = 'current_source_revision_number must identify an immutable revision for the energy record';
  END IF;

  RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER trg_energy_records_current_revision
AFTER INSERT OR UPDATE ON greenledger.energy_records
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION greenledger.assert_current_source_revision();

CREATE CONSTRAINT TRIGGER trg_energy_revisions_current_revision
AFTER INSERT OR DELETE ON greenledger.energy_record_revisions
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION greenledger.assert_current_source_revision();

CREATE OR REPLACE FUNCTION greenledger.assert_factor_dimensions()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, greenledger
AS $$
DECLARE
  dataset_year integer;
BEGIN
  SELECT publication_year
  INTO dataset_year
  FROM greenledger.emission_factor_datasets
  WHERE id = NEW.dataset_id;

  IF dataset_year <> NEW.factor_year THEN
    RAISE EXCEPTION USING
      ERRCODE = '23514',
      MESSAGE = 'factor_year must equal its dataset publication_year';
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_emission_factors_dimensions
BEFORE INSERT OR UPDATE ON greenledger.emission_factors
FOR EACH ROW EXECUTE FUNCTION greenledger.assert_factor_dimensions();

CREATE OR REPLACE FUNCTION greenledger.assert_emission_provenance()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, greenledger
AS $$
DECLARE
  factor_row greenledger.emission_factors%ROWTYPE;
  allocation_month date;
  allocation_kwh numeric;
  record_energy_type greenledger.energy_type;
BEGIN
  SELECT *
  INTO factor_row
  FROM greenledger.emission_factors
  WHERE dataset_id = NEW.dataset_id
    AND id = NEW.factor_id;

  SELECT allocation.analysis_month, allocation.allocated_kwh, revision.energy_type
  INTO allocation_month, allocation_kwh, record_energy_type
  FROM greenledger.calendar_allocations AS allocation
  JOIN greenledger.calculation_runs AS run
    ON run.organisation_id = allocation.organisation_id
   AND run.id = allocation.calculation_run_id
  JOIN greenledger.energy_record_revisions AS revision
    ON revision.organisation_id = run.organisation_id
   AND revision.id = run.source_revision_id
  WHERE allocation.organisation_id = NEW.organisation_id
    AND allocation.id = NEW.allocation_id;

  IF NOT FOUND
    OR NEW.factor_year <> factor_row.factor_year
    OR NEW.factor_value <> factor_row.factor_value
    OR NEW.factor_unit <> factor_row.factor_unit
    OR NEW.scope <> factor_row.scope
    OR NEW.calorific_basis <> factor_row.calorific_basis
    OR NEW.factor_year <> EXTRACT(YEAR FROM allocation_month)::integer
    OR NEW.activity_kwh <> allocation_kwh
    OR factor_row.energy_type <> record_energy_type THEN
    RAISE EXCEPTION USING
      ERRCODE = '23514',
      MESSAGE = 'emissions result must reproduce its exact allocation and factor provenance';
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_emission_calculations_provenance
BEFORE INSERT OR UPDATE ON greenledger.emission_calculations
FOR EACH ROW EXECUTE FUNCTION greenledger.assert_emission_provenance();

CREATE OR REPLACE FUNCTION greenledger.assert_allocation_source_bounds()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, greenledger
AS $$
DECLARE
  source_start date;
  source_end date;
BEGIN
  SELECT revision.billing_start_date, revision.billing_end_date
  INTO source_start, source_end
  FROM greenledger.calculation_runs AS run
  JOIN greenledger.energy_record_revisions AS revision
    ON revision.organisation_id = run.organisation_id
   AND revision.id = run.source_revision_id
  WHERE run.organisation_id = NEW.organisation_id
    AND run.id = NEW.calculation_run_id;

  IF NOT FOUND
    OR NEW.segment_start_date < source_start
    OR NEW.segment_end_date > source_end
    OR NEW.billing_days <> source_end - source_start + 1 THEN
    RAISE EXCEPTION USING
      ERRCODE = '23514',
      MESSAGE = 'an allocation segment and billing-day count must be bounded by its source revision';
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_calendar_allocations_source_bounds
BEFORE INSERT OR UPDATE ON greenledger.calendar_allocations
FOR EACH ROW EXECUTE FUNCTION greenledger.assert_allocation_source_bounds();

CREATE OR REPLACE FUNCTION greenledger.assert_calculation_run_complete(run_id_to_check uuid)
RETURNS void
LANGUAGE plpgsql
SET search_path = pg_catalog, greenledger
AS $$
DECLARE
  run_row greenledger.calculation_runs%ROWTYPE;
  revision_row greenledger.energy_record_revisions%ROWTYPE;
  totals record;
  expected_months integer;
BEGIN
  SELECT *
  INTO run_row
  FROM greenledger.calculation_runs
  WHERE id = run_id_to_check;

  IF NOT FOUND OR run_row.status <> 'SUCCEEDED' THEN
    RETURN;
  END IF;

  SELECT *
  INTO revision_row
  FROM greenledger.energy_record_revisions
  WHERE id = run_row.source_revision_id;

  SELECT COUNT(*)
  INTO expected_months
  FROM GENERATE_SERIES(
    DATE_TRUNC('month', revision_row.billing_start_date)::date,
    DATE_TRUNC('month', revision_row.billing_end_date)::date,
    INTERVAL '1 month'
  );

  SELECT
    COUNT(*) AS allocation_count,
    COALESCE(SUM(allocated_kwh), 0) AS kwh_sum,
    COALESCE(SUM(allocated_cost_gbp), 0) AS cost_sum,
    COUNT(allocated_consumption_charge_gbp) AS consumption_charge_count,
    COALESCE(SUM(allocated_consumption_charge_gbp), 0) AS consumption_charge_sum,
    COUNT(allocated_standing_charge_gbp) AS standing_charge_count,
    COALESCE(SUM(allocated_standing_charge_gbp), 0) AS standing_charge_sum,
    COUNT(allocated_vat_gbp) AS vat_count,
    COALESCE(SUM(allocated_vat_gbp), 0) AS vat_sum,
    COUNT(allocated_levies_gbp) AS levies_count,
    COALESCE(SUM(allocated_levies_gbp), 0) AS levies_sum,
    COUNT(allocated_discounts_adjustments_gbp) AS adjustments_count,
    COALESCE(SUM(allocated_discounts_adjustments_gbp), 0) AS adjustments_sum
  INTO totals
  FROM greenledger.calendar_allocations
  WHERE calculation_run_id = run_row.id;

  IF totals.allocation_count <> expected_months
    OR totals.kwh_sum <> revision_row.consumption_kwh
    OR totals.cost_sum <> revision_row.final_amount_gbp THEN
    RAISE EXCEPTION USING
      ERRCODE = '23514',
      MESSAGE = 'a successful calculation must have a complete monthly allocation whose totals match its source revision';
  END IF;

  IF (revision_row.consumption_charge_gbp IS NULL AND totals.consumption_charge_count <> 0)
    OR (revision_row.consumption_charge_gbp IS NOT NULL AND (
      totals.consumption_charge_count <> totals.allocation_count
      OR totals.consumption_charge_sum <> revision_row.consumption_charge_gbp
    ))
    OR (revision_row.standing_charge_gbp IS NULL AND totals.standing_charge_count <> 0)
    OR (revision_row.standing_charge_gbp IS NOT NULL AND (
      totals.standing_charge_count <> totals.allocation_count
      OR totals.standing_charge_sum <> revision_row.standing_charge_gbp
    ))
    OR (revision_row.vat_gbp IS NULL AND totals.vat_count <> 0)
    OR (revision_row.vat_gbp IS NOT NULL AND (
      totals.vat_count <> totals.allocation_count
      OR totals.vat_sum <> revision_row.vat_gbp
    ))
    OR (revision_row.levies_gbp IS NULL AND totals.levies_count <> 0)
    OR (revision_row.levies_gbp IS NOT NULL AND (
      totals.levies_count <> totals.allocation_count
      OR totals.levies_sum <> revision_row.levies_gbp
    ))
    OR (revision_row.discounts_adjustments_gbp IS NULL AND totals.adjustments_count <> 0)
    OR (revision_row.discounts_adjustments_gbp IS NOT NULL AND (
      totals.adjustments_count <> totals.allocation_count
      OR totals.adjustments_sum <> revision_row.discounts_adjustments_gbp
    )) THEN
    RAISE EXCEPTION USING
      ERRCODE = '23514',
      MESSAGE = 'allocated optional cost components must reproduce the source revision exactly';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM greenledger.calendar_allocations AS allocation
    LEFT JOIN greenledger.emission_calculations AS emissions
      ON emissions.organisation_id = allocation.organisation_id
     AND emissions.allocation_id = allocation.id
    WHERE allocation.calculation_run_id = run_row.id
    GROUP BY allocation.id
    HAVING COUNT(emissions.id) <> 1
  ) THEN
    RAISE EXCEPTION USING
      ERRCODE = '23514',
      MESSAGE = 'every successful allocation requires exactly one emissions result';
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION greenledger.assert_calculation_run_complete_from_trigger()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, greenledger
AS $$
DECLARE
  affected_run_id uuid;
BEGIN
  IF TG_TABLE_NAME = 'calculation_runs' THEN
    affected_run_id := COALESCE(NEW.id, OLD.id);
  ELSIF TG_TABLE_NAME = 'calendar_allocations' THEN
    affected_run_id := COALESCE(NEW.calculation_run_id, OLD.calculation_run_id);
  ELSE
    SELECT calculation_run_id
    INTO affected_run_id
    FROM greenledger.calendar_allocations
    WHERE id = COALESCE(NEW.allocation_id, OLD.allocation_id);
  END IF;

  IF affected_run_id IS NOT NULL THEN
    PERFORM greenledger.assert_calculation_run_complete(affected_run_id);
  END IF;

  RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER trg_calculation_runs_complete
AFTER INSERT OR UPDATE ON greenledger.calculation_runs
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION greenledger.assert_calculation_run_complete_from_trigger();

CREATE CONSTRAINT TRIGGER trg_calendar_allocations_complete
AFTER INSERT OR UPDATE OR DELETE ON greenledger.calendar_allocations
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION greenledger.assert_calculation_run_complete_from_trigger();

CREATE CONSTRAINT TRIGGER trg_emission_calculations_complete
AFTER INSERT OR UPDATE OR DELETE ON greenledger.emission_calculations
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION greenledger.assert_calculation_run_complete_from_trigger();

CREATE OR REPLACE FUNCTION greenledger.assert_active_calculation_pointer()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, greenledger
AS $$
BEGIN
  IF NEW.active_calculation_run_id IS NULL THEN
    RETURN NULL;
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM greenledger.calculation_runs AS run
    WHERE run.id = NEW.active_calculation_run_id
      AND run.organisation_id = NEW.organisation_id
      AND run.energy_record_id = NEW.id
      AND run.source_revision_number = NEW.current_source_revision_number
      AND run.status = 'SUCCEEDED'
  ) THEN
    RAISE EXCEPTION USING
      ERRCODE = '23514',
      MESSAGE = 'active_calculation_run_id must identify a complete successful run for the current revision';
  END IF;

  PERFORM greenledger.assert_calculation_run_complete(NEW.active_calculation_run_id);
  RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER trg_energy_records_active_calculation
AFTER INSERT OR UPDATE OF active_calculation_run_id, current_source_revision_number
ON greenledger.energy_records
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION greenledger.assert_active_calculation_pointer();

CREATE OR REPLACE FUNCTION greenledger.assert_import_row_expiry()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, greenledger
AS $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM greenledger.temporary_import_uploads
    WHERE organisation_id = NEW.organisation_id
      AND id = NEW.temporary_upload_id
      AND expires_at = NEW.expires_at
  ) THEN
    RAISE EXCEPTION USING
      ERRCODE = '23514',
      MESSAGE = 'an import row result must share its upload expiry';
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_import_row_results_expiry
BEFORE INSERT OR UPDATE ON greenledger.import_row_results
FOR EACH ROW EXECUTE FUNCTION greenledger.assert_import_row_expiry();

CREATE OR REPLACE FUNCTION greenledger.assert_import_batch_commit()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, greenledger
AS $$
DECLARE
  created_record_count integer;
BEGIN
  SELECT COUNT(*)
  INTO created_record_count
  FROM greenledger.energy_records
  WHERE organisation_id = NEW.organisation_id
    AND import_batch_id = NEW.id;

  IF created_record_count <> NEW.valid_count THEN
    RAISE EXCEPTION USING
      ERRCODE = '23514',
      MESSAGE = 'a committed import batch valid_count must equal its created energy-record count';
  END IF;

  RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER trg_import_batches_commit_count
AFTER INSERT ON greenledger.import_batches
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION greenledger.assert_import_batch_commit();

CREATE OR REPLACE FUNCTION greenledger.assert_baseline_complete(baseline_id_to_check uuid)
RETURNS void
LANGUAGE plpgsql
SET search_path = pg_catalog, greenledger
AS $$
DECLARE
  baseline_row greenledger.baselines%ROWTYPE;
BEGIN
  SELECT *
  INTO baseline_row
  FROM greenledger.baselines
  WHERE id = baseline_id_to_check;

  IF NOT FOUND OR baseline_row.status <> 'ACTIVE_LOCKED' THEN
    RETURN;
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM greenledger.baseline_allocations
    WHERE organisation_id = baseline_row.organisation_id
      AND baseline_id = baseline_row.id
  ) THEN
    RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'an activated baseline requires at least one locked allocation';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM greenledger.baseline_allocations AS link
    JOIN greenledger.calendar_allocations AS allocation
      ON allocation.organisation_id = link.organisation_id
     AND allocation.id = link.allocation_id
    JOIN greenledger.calculation_runs AS run
      ON run.organisation_id = allocation.organisation_id
     AND run.id = allocation.calculation_run_id
    WHERE link.organisation_id = baseline_row.organisation_id
      AND link.baseline_id = baseline_row.id
      AND (
        allocation.analysis_month < DATE_TRUNC('month', baseline_row.period_start)::date
        OR allocation.analysis_month > DATE_TRUNC('month', baseline_row.period_end)::date
        OR run.status <> 'SUCCEEDED'
        OR NOT EXISTS (
          SELECT 1
          FROM greenledger.emission_calculations AS emissions
          WHERE emissions.organisation_id = allocation.organisation_id
            AND emissions.allocation_id = allocation.id
        )
      )
  ) THEN
    RAISE EXCEPTION USING
      ERRCODE = '23514',
      MESSAGE = 'activated baseline allocations must fall within the period and belong to successful calculations';
  END IF;

  IF EXISTS (
    (
      SELECT DISTINCT emissions.dataset_id
      FROM greenledger.baseline_allocations AS link
      JOIN greenledger.emission_calculations AS emissions
        ON emissions.organisation_id = link.organisation_id
       AND emissions.allocation_id = link.allocation_id
      WHERE link.organisation_id = baseline_row.organisation_id
        AND link.baseline_id = baseline_row.id
      EXCEPT
      SELECT dataset_id
      FROM greenledger.baseline_factor_datasets
      WHERE organisation_id = baseline_row.organisation_id
        AND baseline_id = baseline_row.id
    )
    UNION ALL
    (
      SELECT dataset_id
      FROM greenledger.baseline_factor_datasets
      WHERE organisation_id = baseline_row.organisation_id
        AND baseline_id = baseline_row.id
      EXCEPT
      SELECT DISTINCT emissions.dataset_id
      FROM greenledger.baseline_allocations AS link
      JOIN greenledger.emission_calculations AS emissions
        ON emissions.organisation_id = link.organisation_id
       AND emissions.allocation_id = link.allocation_id
      WHERE link.organisation_id = baseline_row.organisation_id
        AND link.baseline_id = baseline_row.id
    )
  ) THEN
    RAISE EXCEPTION USING
      ERRCODE = '23514',
      MESSAGE = 'an activated baseline must lock exactly the factor datasets used by its allocations';
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION greenledger.assert_baseline_complete_from_trigger()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, greenledger
AS $$
DECLARE
  affected_baseline_id uuid;
BEGIN
  affected_baseline_id := CASE
    WHEN TG_TABLE_NAME = 'baselines' THEN COALESCE(NEW.id, OLD.id)
    ELSE COALESCE(NEW.baseline_id, OLD.baseline_id)
  END;

  PERFORM greenledger.assert_baseline_complete(affected_baseline_id);
  RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER trg_baselines_complete
AFTER INSERT OR UPDATE ON greenledger.baselines
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION greenledger.assert_baseline_complete_from_trigger();

CREATE CONSTRAINT TRIGGER trg_baseline_allocations_complete
AFTER INSERT OR UPDATE OR DELETE ON greenledger.baseline_allocations
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION greenledger.assert_baseline_complete_from_trigger();

CREATE CONSTRAINT TRIGGER trg_baseline_factor_datasets_complete
AFTER INSERT OR UPDATE OR DELETE ON greenledger.baseline_factor_datasets
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION greenledger.assert_baseline_complete_from_trigger();

CREATE OR REPLACE FUNCTION greenledger.assert_recommendation_enhancement()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, greenledger
AS $$
DECLARE
  request_set_id uuid;
  recommendation_set_id uuid;
  decision_membership_id uuid;
BEGIN
  SELECT recommendation_set_id
  INTO request_set_id
  FROM greenledger.ai_enhancement_requests
  WHERE organisation_id = NEW.organisation_id
    AND id = NEW.request_id;

  SELECT recommendation_set_id
  INTO recommendation_set_id
  FROM greenledger.recommendations
  WHERE organisation_id = NEW.organisation_id
    AND id = NEW.recommendation_id;

  IF request_set_id IS NULL
    OR recommendation_set_id IS NULL
    OR request_set_id <> recommendation_set_id THEN
    RAISE EXCEPTION USING
      ERRCODE = '23514',
      MESSAGE = 'an AI enhancement request and recommendation must belong to the same recommendation set';
  END IF;

  decision_membership_id := CASE NEW.status
    WHEN 'ACCEPTED' THEN NEW.accepted_by_membership_id
    WHEN 'DISMISSED' THEN NEW.dismissed_by_membership_id
    ELSE NULL
  END;

  IF decision_membership_id IS NOT NULL AND NOT EXISTS (
    SELECT 1
    FROM greenledger.memberships
    WHERE organisation_id = NEW.organisation_id
      AND id = decision_membership_id
      AND status = 'ACTIVE'
      AND role IN ('OPERATIONS_MANAGER', 'FINANCE_MANAGER')
  ) THEN
    RAISE EXCEPTION USING
      ERRCODE = '42501',
      MESSAGE = 'only an active operations or finance manager may decide an AI enhancement';
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_recommendation_enhancements_validate
BEFORE INSERT OR UPDATE ON greenledger.recommendation_enhancements
FOR EACH ROW EXECUTE FUNCTION greenledger.assert_recommendation_enhancement();

CREATE OR REPLACE FUNCTION greenledger.assert_report_snapshot_scope()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, greenledger
AS $$
BEGIN
  IF TG_OP = 'UPDATE'
    AND NEW.organisation_id = OLD.organisation_id
    AND NEW.created_by_membership_id = OLD.created_by_membership_id
    AND NEW.data_scope = OLD.data_scope THEN
    RETURN NEW;
  END IF;

  IF NEW.data_scope = 'REPORT_WITH_CSV' AND NOT EXISTS (
    SELECT 1
    FROM greenledger.memberships
    WHERE organisation_id = NEW.organisation_id
      AND id = NEW.created_by_membership_id
      AND status = 'ACTIVE'
      AND role IN ('OPERATIONS_MANAGER', 'FINANCE_MANAGER')
  ) THEN
    RAISE EXCEPTION USING
      ERRCODE = '42501',
      MESSAGE = 'REPORT_WITH_CSV snapshots require an active operations or finance manager';
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_report_snapshots_scope
BEFORE INSERT OR UPDATE ON greenledger.report_snapshots
FOR EACH ROW EXECUTE FUNCTION greenledger.assert_report_snapshot_scope();

CREATE OR REPLACE FUNCTION greenledger.assert_organisation_export_actor()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, greenledger
AS $$
BEGIN
  IF TG_OP = 'UPDATE'
    AND NEW.organisation_id = OLD.organisation_id
    AND NEW.requested_by_membership_id = OLD.requested_by_membership_id
    AND NEW.export_scope = OLD.export_scope
    AND NEW.closure_id IS NOT DISTINCT FROM OLD.closure_id THEN
    RETURN NEW;
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM greenledger.memberships
    WHERE organisation_id = NEW.organisation_id
      AND id = NEW.requested_by_membership_id
      AND status = 'ACTIVE'
      AND role = 'OPERATIONS_MANAGER'
  ) THEN
    RAISE EXCEPTION USING
      ERRCODE = '42501',
      MESSAGE = 'an organisation data export requires an active operations manager';
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_organisation_data_exports_actor
BEFORE INSERT OR UPDATE ON greenledger.organisation_data_exports
FOR EACH ROW EXECUTE FUNCTION greenledger.assert_organisation_export_actor();

CREATE OR REPLACE FUNCTION greenledger.assert_closure_organisation_state()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, greenledger
AS $$
DECLARE
  organisation_status_value greenledger.organisation_status;
BEGIN
  SELECT status
  INTO organisation_status_value
  FROM greenledger.organisations
  WHERE id = NEW.organisation_id;

  IF NOT FOUND THEN
    RETURN NULL;
  END IF;

  IF (NEW.status = 'RECOVERY_OPEN' AND organisation_status_value <> 'CLOSURE_PENDING')
    OR (NEW.status = 'REACTIVATED' AND organisation_status_value <> 'ACTIVE')
    OR (NEW.status IN ('LIVE_DATA_DELETED', 'BACKUP_RETENTION') AND organisation_status_value <> 'LIVE_DATA_DELETED')
    OR (
      NEW.status = 'EXCEPTION_ACTIVE'
      AND (
        (NEW.exception_scope = 'LIVE_DATA_DELETION' AND organisation_status_value <> 'CLOSURE_PENDING')
        OR (NEW.exception_scope = 'BACKUP_EXPIRY' AND organisation_status_value <> 'LIVE_DATA_DELETED')
      )
    )
    OR (NEW.status = 'FULLY_EXPIRED' AND organisation_status_value <> 'FULLY_EXPIRED') THEN
    RAISE EXCEPTION USING
      ERRCODE = '23514',
      MESSAGE = 'organisation and closure lifecycle states must transition together';
  END IF;

  RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER trg_organisation_closures_state
AFTER INSERT OR UPDATE ON greenledger.organisation_closures
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION greenledger.assert_closure_organisation_state();

CREATE OR REPLACE FUNCTION greenledger.assert_organisation_closure_state()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, greenledger
AS $$
BEGIN
  IF NEW.status = 'ACTIVE' AND EXISTS (
    SELECT 1
    FROM greenledger.organisation_closures
    WHERE organisation_id = NEW.id
      AND status IN ('RECOVERY_OPEN', 'LIVE_DATA_DELETED', 'BACKUP_RETENTION', 'EXCEPTION_ACTIVE')
  ) THEN
    RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'an active organisation cannot have an open closure process';
  END IF;

  IF NEW.status = 'CLOSURE_PENDING' AND NOT EXISTS (
    SELECT 1
    FROM greenledger.organisation_closures
    WHERE organisation_id = NEW.id
      AND (
        status = 'RECOVERY_OPEN'
        OR (status = 'EXCEPTION_ACTIVE' AND exception_scope = 'LIVE_DATA_DELETION')
      )
  ) THEN
    RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'a closure-pending organisation requires an open recovery or live-deletion exception state';
  END IF;

  IF NEW.status = 'LIVE_DATA_DELETED' AND NOT EXISTS (
    SELECT 1
    FROM greenledger.organisation_closures
    WHERE organisation_id = NEW.id
      AND (
        status IN ('LIVE_DATA_DELETED', 'BACKUP_RETENTION')
        OR (status = 'EXCEPTION_ACTIVE' AND exception_scope = 'BACKUP_EXPIRY')
      )
  ) THEN
    RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'a live-data-deleted organisation requires a matching closure state';
  END IF;

  IF NEW.status = 'FULLY_EXPIRED' AND NOT EXISTS (
    SELECT 1
    FROM greenledger.organisation_closures
    WHERE organisation_id = NEW.id
      AND status = 'FULLY_EXPIRED'
  ) THEN
    RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'a fully expired organisation requires a fully expired closure receipt';
  END IF;

  RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER trg_organisations_closure_state
AFTER INSERT OR UPDATE ON greenledger.organisations
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION greenledger.assert_organisation_closure_state();

CREATE OR REPLACE FUNCTION greenledger.assert_rate_limit_scope_exists()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, greenledger
AS $$
BEGIN
  IF NEW.scope_type = 'USER' AND NOT EXISTS (
    SELECT 1 FROM greenledger.app_users WHERE id = NEW.scope_id AND status = 'ACTIVE'
  ) THEN
    RAISE EXCEPTION USING ERRCODE = '23503', MESSAGE = 'a user rate-limit scope must identify an active application user';
  END IF;

  IF NEW.scope_type = 'ORGANISATION' AND NOT EXISTS (
    SELECT 1 FROM greenledger.organisations WHERE id = NEW.scope_id AND status <> 'FULLY_EXPIRED'
  ) THEN
    RAISE EXCEPTION USING ERRCODE = '23503', MESSAGE = 'an organisation rate-limit scope must identify a live organisation receipt';
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_rate_limit_buckets_scope
BEFORE INSERT OR UPDATE ON greenledger.rate_limit_buckets
FOR EACH ROW EXECUTE FUNCTION greenledger.assert_rate_limit_scope_exists();

CREATE OR REPLACE FUNCTION greenledger.assert_job_recovery_lineage()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, greenledger
AS $$
DECLARE
  prior_run greenledger.scheduled_job_runs%ROWTYPE;
BEGIN
  IF NEW.recovered_from_run_id IS NULL THEN
    RETURN NEW;
  END IF;

  SELECT *
  INTO prior_run
  FROM greenledger.scheduled_job_runs
  WHERE id = NEW.recovered_from_run_id;

  IF NOT FOUND
    OR prior_run.job_name <> NEW.job_name
    OR prior_run.scheduled_for <> NEW.scheduled_for
    OR prior_run.status NOT IN ('FAILED', 'ABANDONED', 'PARTIAL_FAILURE')
    OR NEW.attempt_number <> prior_run.attempt_number + 1 THEN
    RAISE EXCEPTION USING
      ERRCODE = '23514',
      MESSAGE = 'a recovered job run must continue the same failed schedule with the next attempt number';
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_scheduled_job_runs_recovery
BEFORE INSERT OR UPDATE ON greenledger.scheduled_job_runs
FOR EACH ROW EXECUTE FUNCTION greenledger.assert_job_recovery_lineage();

-- ---------------------------------------------------------------------------
-- 4. Append-only and terminal-state protection
-- ---------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION greenledger.tenant_hard_delete_allowed(organisation_id_to_check uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SET search_path = pg_catalog, greenledger
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM greenledger.organisations
    WHERE id = organisation_id_to_check
      AND status IN ('LIVE_DATA_DELETED', 'FULLY_EXPIRED')
  )
$$;

CREATE OR REPLACE FUNCTION greenledger.deny_update_or_delete()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, greenledger
AS $$
BEGIN
  IF greenledger.tenant_hard_delete_allowed(
    NULLIF(TO_JSONB(OLD) ->> 'organisation_id', '')::uuid
  ) THEN
    RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
  END IF;

  RAISE EXCEPTION USING
    ERRCODE = '55000',
    MESSAGE = FORMAT('%I is append-only', TG_TABLE_NAME);
END;
$$;

CREATE TRIGGER trg_audit_events_append_only
BEFORE UPDATE OR DELETE ON greenledger.audit_events
FOR EACH ROW EXECUTE FUNCTION greenledger.deny_update_or_delete();

CREATE TRIGGER trg_energy_record_revisions_append_only
BEFORE UPDATE OR DELETE ON greenledger.energy_record_revisions
FOR EACH ROW EXECUTE FUNCTION greenledger.deny_update_or_delete();

CREATE TRIGGER trg_investigation_notes_append_only
BEFORE UPDATE OR DELETE ON greenledger.investigation_notes
FOR EACH ROW EXECUTE FUNCTION greenledger.deny_update_or_delete();

CREATE TRIGGER trg_import_batches_append_only
BEFORE UPDATE OR DELETE ON greenledger.import_batches
FOR EACH ROW EXECUTE FUNCTION greenledger.deny_update_or_delete();

CREATE TRIGGER trg_recommendations_append_only
BEFORE UPDATE OR DELETE ON greenledger.recommendations
FOR EACH ROW EXECUTE FUNCTION greenledger.deny_update_or_delete();

CREATE TRIGGER trg_energy_relationships_append_only
BEFORE UPDATE OR DELETE ON greenledger.energy_record_relationships
FOR EACH ROW EXECUTE FUNCTION greenledger.deny_update_or_delete();

CREATE OR REPLACE FUNCTION greenledger.protect_terminal_calculation_run()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, greenledger
AS $$
BEGIN
  IF greenledger.tenant_hard_delete_allowed(OLD.organisation_id) THEN
    RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
  END IF;

  IF OLD.status IN ('SUCCEEDED', 'BLOCKED', 'FAILED') THEN
    RAISE EXCEPTION USING ERRCODE = '55000', MESSAGE = 'terminal calculation runs are immutable';
  END IF;

  RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
END;
$$;

CREATE TRIGGER trg_calculation_runs_terminal_immutable
BEFORE UPDATE OR DELETE ON greenledger.calculation_runs
FOR EACH ROW EXECUTE FUNCTION greenledger.protect_terminal_calculation_run();

CREATE OR REPLACE FUNCTION greenledger.protect_calculation_result()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, greenledger
AS $$
DECLARE
  affected_run_id uuid;
  affected_status greenledger.calculation_status;
BEGIN
  IF greenledger.tenant_hard_delete_allowed(
    COALESCE(NEW.organisation_id, OLD.organisation_id)
  ) THEN
    RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
  END IF;

  IF TG_TABLE_NAME = 'calendar_allocations' THEN
    affected_run_id := COALESCE(NEW.calculation_run_id, OLD.calculation_run_id);
  ELSE
    SELECT calculation_run_id
    INTO affected_run_id
    FROM greenledger.calendar_allocations
    WHERE id = COALESCE(NEW.allocation_id, OLD.allocation_id);
  END IF;

  SELECT status
  INTO affected_status
  FROM greenledger.calculation_runs
  WHERE id = affected_run_id;

  IF affected_status IN ('SUCCEEDED', 'BLOCKED', 'FAILED') THEN
    RAISE EXCEPTION USING ERRCODE = '55000', MESSAGE = 'results belonging to a terminal calculation run are immutable';
  END IF;

  RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
END;
$$;

CREATE TRIGGER trg_calendar_allocations_terminal_immutable
BEFORE INSERT OR UPDATE OR DELETE ON greenledger.calendar_allocations
FOR EACH ROW EXECUTE FUNCTION greenledger.protect_calculation_result();

CREATE TRIGGER trg_emission_calculations_terminal_immutable
BEFORE INSERT OR UPDATE OR DELETE ON greenledger.emission_calculations
FOR EACH ROW EXECUTE FUNCTION greenledger.protect_calculation_result();

CREATE OR REPLACE FUNCTION greenledger.protect_factor_dataset()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, greenledger
AS $$
BEGIN
  IF TG_OP = 'DELETE' AND OLD.status <> 'DRAFT' THEN
    RAISE EXCEPTION USING ERRCODE = '55000', MESSAGE = 'activated factor datasets cannot be deleted';
  END IF;

  IF TG_OP = 'UPDATE' AND OLD.status <> 'DRAFT' THEN
    IF NOT (
      OLD.status = 'ACTIVE'
      AND NEW.status = 'SUPERSEDED'
      AND (TO_JSONB(NEW) - 'status') = (TO_JSONB(OLD) - 'status')
    ) THEN
      RAISE EXCEPTION USING ERRCODE = '55000', MESSAGE = 'activated factor datasets are immutable except for supersession';
    END IF;
  END IF;

  RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
END;
$$;

CREATE TRIGGER trg_factor_datasets_immutable
BEFORE UPDATE OR DELETE ON greenledger.emission_factor_datasets
FOR EACH ROW EXECUTE FUNCTION greenledger.protect_factor_dataset();

CREATE OR REPLACE FUNCTION greenledger.protect_emission_factor()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, greenledger
AS $$
BEGIN
  IF EXISTS (
    SELECT 1
    FROM greenledger.emission_factor_datasets
    WHERE id = COALESCE(NEW.dataset_id, OLD.dataset_id)
      AND status <> 'DRAFT'
  ) THEN
    RAISE EXCEPTION USING ERRCODE = '55000', MESSAGE = 'factors in activated datasets are immutable';
  END IF;

  RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
END;
$$;

CREATE TRIGGER trg_emission_factors_immutable
BEFORE UPDATE OR DELETE ON greenledger.emission_factors
FOR EACH ROW EXECUTE FUNCTION greenledger.protect_emission_factor();

CREATE OR REPLACE FUNCTION greenledger.protect_baseline()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, greenledger
AS $$
BEGIN
  IF greenledger.tenant_hard_delete_allowed(OLD.organisation_id) THEN
    RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
  END IF;

  IF TG_OP = 'DELETE' AND OLD.status IN ('ACTIVE_LOCKED', 'SUPERSEDED') THEN
    RAISE EXCEPTION USING ERRCODE = '55000', MESSAGE = 'activated baselines cannot be deleted';
  END IF;

  IF TG_OP = 'UPDATE' AND OLD.status IN ('ACTIVE_LOCKED', 'SUPERSEDED') THEN
    IF NOT (
      OLD.status = 'ACTIVE_LOCKED'
      AND NEW.status = 'SUPERSEDED'
      AND (TO_JSONB(NEW) - 'status') = (TO_JSONB(OLD) - 'status')
    ) THEN
      RAISE EXCEPTION USING ERRCODE = '55000', MESSAGE = 'activated baselines are immutable except for supersession';
    END IF;
  END IF;

  RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
END;
$$;

CREATE TRIGGER trg_baselines_immutable
BEFORE UPDATE OR DELETE ON greenledger.baselines
FOR EACH ROW EXECUTE FUNCTION greenledger.protect_baseline();

CREATE OR REPLACE FUNCTION greenledger.protect_baseline_link()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, greenledger
AS $$
DECLARE
  linked_baseline_id uuid;
BEGIN
  linked_baseline_id := COALESCE(NEW.baseline_id, OLD.baseline_id);

  IF greenledger.tenant_hard_delete_allowed(
    COALESCE(NEW.organisation_id, OLD.organisation_id)
  ) THEN
    RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
  END IF;

  IF EXISTS (
    SELECT 1
    FROM greenledger.baselines
    WHERE id = linked_baseline_id
      AND status IN ('ACTIVE_LOCKED', 'SUPERSEDED')
  ) THEN
    RAISE EXCEPTION USING ERRCODE = '55000', MESSAGE = 'links belonging to an activated baseline are immutable';
  END IF;

  RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
END;
$$;

CREATE TRIGGER trg_baseline_allocations_immutable
BEFORE INSERT OR UPDATE OR DELETE ON greenledger.baseline_allocations
FOR EACH ROW EXECUTE FUNCTION greenledger.protect_baseline_link();

CREATE TRIGGER trg_baseline_factor_datasets_immutable
BEFORE INSERT OR UPDATE OR DELETE ON greenledger.baseline_factor_datasets
FOR EACH ROW EXECUTE FUNCTION greenledger.protect_baseline_link();

CREATE OR REPLACE FUNCTION greenledger.protect_report_snapshot()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, greenledger
AS $$
BEGIN
  IF greenledger.tenant_hard_delete_allowed(OLD.organisation_id) THEN
    RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
  END IF;

  IF TG_OP = 'DELETE' AND OLD.retained_at IS NOT NULL THEN
    RAISE EXCEPTION USING ERRCODE = '55000', MESSAGE = 'retained report snapshots are immutable';
  END IF;

  IF TG_OP = 'UPDATE' THEN
    IF OLD.retained_at IS NOT NULL
      OR NEW.retained_at IS NULL
      OR (TO_JSONB(NEW) - 'retained_at') <> (TO_JSONB(OLD) - 'retained_at') THEN
      RAISE EXCEPTION USING ERRCODE = '55000', MESSAGE = 'report snapshots may only transition once from preview to retained';
    END IF;
  END IF;

  RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
END;
$$;

CREATE TRIGGER trg_report_snapshots_immutable
BEFORE UPDATE OR DELETE ON greenledger.report_snapshots
FOR EACH ROW EXECUTE FUNCTION greenledger.protect_report_snapshot();

-- ---------------------------------------------------------------------------
-- 5. Runtime role, private-schema grants and row-level security
-- ---------------------------------------------------------------------------

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'greenledger_runtime') THEN
    CREATE ROLE greenledger_runtime
      NOLOGIN
      NOSUPERUSER
      NOCREATEDB
      NOCREATEROLE
      NOINHERIT
      NOBYPASSRLS;
  END IF;
END;
$$;

REVOKE ALL ON SCHEMA greenledger FROM PUBLIC;
GRANT USAGE ON SCHEMA greenledger TO greenledger_runtime;

REVOKE ALL ON ALL TABLES IN SCHEMA greenledger FROM PUBLIC;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA greenledger TO greenledger_runtime;

-- Government factor data is loaded and activated only by the reviewed import
-- process using the migration/operator credential.
REVOKE INSERT, UPDATE, DELETE
ON greenledger.emission_factor_datasets, greenledger.emission_factors
FROM greenledger_runtime;
GRANT SELECT
ON greenledger.emission_factor_datasets, greenledger.emission_factors
TO greenledger_runtime;

-- Trigger functions are not application APIs.
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA greenledger FROM PUBLIC;

CREATE OR REPLACE FUNCTION greenledger.current_organisation_id()
RETURNS uuid
LANGUAGE sql
STABLE
SET search_path = pg_catalog
AS $$
  SELECT NULLIF(CURRENT_SETTING('app.current_organisation_id', true), '')::uuid
$$;

CREATE OR REPLACE FUNCTION greenledger.current_app_user_id()
RETURNS uuid
LANGUAGE sql
STABLE
SET search_path = pg_catalog
AS $$
  SELECT NULLIF(CURRENT_SETTING('app.current_user_id', true), '')::uuid
$$;

CREATE OR REPLACE FUNCTION greenledger.current_membership_id()
RETURNS uuid
LANGUAGE sql
STABLE
SET search_path = pg_catalog
AS $$
  SELECT NULLIF(CURRENT_SETTING('app.current_membership_id', true), '')::uuid
$$;

CREATE OR REPLACE FUNCTION greenledger.current_auth_subject()
RETURNS uuid
LANGUAGE sql
STABLE
SET search_path = pg_catalog
AS $$
  SELECT NULLIF(CURRENT_SETTING('app.current_auth_subject', true), '')::uuid
$$;

GRANT EXECUTE ON FUNCTION greenledger.current_organisation_id() TO greenledger_runtime;
GRANT EXECUTE ON FUNCTION greenledger.current_app_user_id() TO greenledger_runtime;
GRANT EXECUTE ON FUNCTION greenledger.current_membership_id() TO greenledger_runtime;
GRANT EXECUTE ON FUNCTION greenledger.current_auth_subject() TO greenledger_runtime;

ALTER TABLE greenledger.app_users ENABLE ROW LEVEL SECURITY;
ALTER TABLE greenledger.app_users FORCE ROW LEVEL SECURITY;

CREATE POLICY app_users_context_policy
ON greenledger.app_users
FOR ALL
TO greenledger_runtime
USING (
  id = greenledger.current_app_user_id()
  OR auth_subject = greenledger.current_auth_subject()
  OR EXISTS (
    SELECT 1
    FROM greenledger.memberships AS target_membership
    WHERE target_membership.user_id = app_users.id
      AND target_membership.organisation_id = greenledger.current_organisation_id()
  )
)
WITH CHECK (
  id = greenledger.current_app_user_id()
  OR auth_subject = greenledger.current_auth_subject()
);

ALTER TABLE greenledger.organisations ENABLE ROW LEVEL SECURITY;
ALTER TABLE greenledger.organisations FORCE ROW LEVEL SECURITY;

CREATE POLICY organisations_context_policy
ON greenledger.organisations
FOR ALL
TO greenledger_runtime
USING (id = greenledger.current_organisation_id())
WITH CHECK (id = greenledger.current_organisation_id());

DO $$
DECLARE
  tenant_table text;
BEGIN
  FOREACH tenant_table IN ARRAY ARRAY[
    'memberships',
    'invitations',
    'business_profiles',
    'organisation_settings',
    'energy_records',
    'cost_breakdowns',
    'energy_record_revisions',
    'energy_record_relationships',
    'calculation_runs',
    'calendar_allocations',
    'emission_calculations',
    'baselines',
    'baseline_factor_datasets',
    'baseline_allocations',
    'temporary_import_uploads',
    'import_row_results',
    'import_batches',
    'usage_anomalies',
    'investigation_notes',
    'recommendation_sets',
    'recommendations',
    'ai_enhancement_requests',
    'recommendation_enhancements',
    'report_snapshots',
    'report_exports',
    'audit_events',
    'organisation_data_exports',
    'organisation_closures'
  ]
  LOOP
    EXECUTE FORMAT('ALTER TABLE greenledger.%I ENABLE ROW LEVEL SECURITY', tenant_table);
    EXECUTE FORMAT('ALTER TABLE greenledger.%I FORCE ROW LEVEL SECURITY', tenant_table);
    EXECUTE FORMAT(
      'CREATE POLICY %I ON greenledger.%I FOR ALL TO greenledger_runtime '
      || 'USING (organisation_id = greenledger.current_organisation_id()) '
      || 'WITH CHECK (organisation_id = greenledger.current_organisation_id())',
      tenant_table || '_context_policy',
      tenant_table
    );
  END LOOP;
END;
$$;

-- Operational tables have no tenant business payload. They remain private to
-- the runtime group role and are never granted to Supabase Data API roles.
GRANT SELECT, INSERT, UPDATE, DELETE
ON greenledger.scheduled_job_runs, greenledger.rate_limit_buckets
TO greenledger_runtime;

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'anon') THEN
    REVOKE ALL ON SCHEMA greenledger FROM anon;
  END IF;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'authenticated') THEN
    REVOKE ALL ON SCHEMA greenledger FROM authenticated;
  END IF;
END;
$$;

-- New tables created by later migrations must not silently inherit public
-- privileges. Run these statements as the same owner used by Prisma Migrate.
ALTER DEFAULT PRIVILEGES IN SCHEMA greenledger
  REVOKE ALL ON TABLES FROM PUBLIC;
ALTER DEFAULT PRIVILEGES IN SCHEMA greenledger
  REVOKE ALL ON FUNCTIONS FROM PUBLIC;

RESET search_path;
RESET statement_timeout;
RESET lock_timeout;

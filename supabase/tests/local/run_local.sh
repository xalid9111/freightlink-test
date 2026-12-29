#!/usr/bin/env bash
# =====================================================================
# LOCAL TEST RUNNER — disposable PostgreSQL only. Never point this at
# the production database: it DROPS and recreates the target database
# (and refuses to run unless the database name contains "test").
#
# Usage:
#   PGHOST=/path/to/socket PGPORT=5432 PGUSER=postgres \
#     supabase/tests/local/run_local.sh before   # 0001–0017, reproduce issues
#   ... run_local.sh after                       # 0001–0017 + fixtures, then
#                                                # 0018–0020, all suites,
#                                                # data-preservation and
#                                                # idempotency checks
# =====================================================================
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
MIG="$HERE/../../migrations"
DB="${TEST_DB:-freightlink_test}"
MODE="${1:-after}"
export PGOPTIONS="${PGOPTIONS:-} -c client_min_messages=warning"
PSQL=(psql -X -v ON_ERROR_STOP=1 -q)
NEW=(0018_package1_security.sql 0019_package1b_security.sql 0020_advertiser_campaign_details.sql 0021_ad_templates_receipts.sql 0022_ad_template_logo.sql 0023_ads_standard_layout.sql 0024_ads_admin_edit.sql 0025_ads_feed_layout.sql 0026_ads_order_no_repeat.sql 0027_service_category_advertising.sql 0028_services_autopublish_pro.sql 0029_service_ads.sql 0030_whatsapp_verify_poc.sql 0031_profile_catalog_message_delete.sql 0032_own_ad_background.sql 0033_ads_arial_font.sql 0034_autofix.sql 0035_catalog_sort_order.sql 0036_service_category_tarp.sql 0037_finance_payments.sql 0038_ad_template_audience_fn.sql 0039_user_activities.sql 0040_market.sql 0041_market_autopublish.sql 0042_autofix_cleanup.sql 0043_service_category_spare_parts.sql 0044_market_hero_vip.sql 0045_founder_protection.sql 0046_cargo_payment_terms.sql 0047_cargo_payment_choices.sql 0048_founder_silent_delete.sql 0049_page_banners.sql 0050_page_banner_text_toggle.sql 0051_page_banner_focus.sql 0052_page_banner_zoom.sql 0053_market_exact_location.sql 0054_market_vip_test_activates.sql 0055_cargo_categories.sql 0056_finish_service_ads.sql 0057_autofix_resolve_hidden.sql 0058_cargo_pictures_favorites.sql 0059_cargo_vip_rows.sql 0060_cargo_photos_contact.sql 0061_cargo_active.sql 0062_cargo_vip_buy.sql 0063_cargo_new_types.sql 0064_market_catalog_body_type.sql 0065_market_truck_options.sql 0066_market_promotions.sql 0067_cargo_promotions.sql 0068_site_access.sql 0069_job_center.sql 0070_job_vacancy_wizard.sql 0071_job_vacancy_delete.sql 0072_job_forms.sql 0073_job_schedules.sql 0074_user_birth_date.sql 0075_user_age_public.sql 0076_night_theme.sql 0077_tir_parks.sql 0078_tir_park_reviews_photos.sql 0079_tir_park_booking.sql 0080_tir_park_direct_payment.sql 0081_tir_park_booking_card.sql 0082_tir_park_booking_plate.sql 0083_admin_purge.sql 0084_admin_purge_tir_parks.sql 0085_tir_park_receipt_notice.sql 0086_tir_park_owner_panel.sql 0087_tir_park_workers.sql 0088_tir_park_worker_approval.sql 0089_tir_park_worker_admin.sql 0090_tir_park_stay_rate_follow.sql 0091_tir_park_capacity_fix.sql 0092_tir_park_booking_plates.sql 0093_place_promotions.sql 0094_tir_park_income.sql 0095_place_promo_activate.sql 0096_profile_covers.sql 0097_service_shop_profile.sql 0098_services_publish_without_admin.sql 0099_no_admin_approval_services_spots.sql 0100_no_user_spots_service_chat_context.sql 0101_premium_places.sql 0102_place_premium_places.sql 0103_place_premium_tir_bazari_loads.sql 0104_verified_account.sql 0105_verified_badge_everywhere.sql 0106_user_favorites.sql 0107_guest_browsing.sql 0108_shops_banner.sql 0109_cargo_feed_pages.sql 0110_ad_business.sql 0111_ad_business_day_expenses.sql 0112_ad_business_day_auto_close.sql 0113_ad_business_texts_card.sql 0114_ad_business_result_texts.sql 0115_ad_business_delete_day_months.sql 0116_ad_business_month_import.sql 0117_osm_truck_parks.sql 0118_empty_truck_ads.sql 0119_deleted_user_ads_self_delete.sql 0120_support_reports.sql 0121_web_push.sql 0122_phone_hidden_gender.sql 0123_phone_hidden_chief_admin.sql 0124_site_logos.sql 0125_promote_any_ad.sql 0126_ad_business_company_delete.sql 0127_hidden_phone_hides_email.sql 0128_notice_center.sql 0129_users_add_parks.sql 0130_fleet.sql 0131_fleet_driver_invite.sql 0132_ad_business_worker_fix.sql 0133_ad_business_month_target.sql 0134_login_allowlist.sql 0135_user_blocks.sql 0136_user_blocks_silent.sql 0137_ui_style_neumorph.sql 0138_startup_animation.sql 0139_market_item_condition.sql 0140_market_barter_credit_volume.sql 0141_ad_business_debts.sql 0142_ad_business_debt_phone.sql 0143_ad_business_notices.sql 0144_ad_business_salary_kassa.sql 0145_ad_business_kassa_salary_button.sql 0146_ad_business_kassa_chief_close.sql 0147_ad_business_salary_double_fix.sql 0148_ad_business_delete_day_salary.sql 0149_ad_business_kassa_owed_reopen.sql 0150_ad_business_salary_bonus.sql 0151_ad_business_admin_bonus.sql 0152_ad_business_admin_bonus_edit.sql 0153_ad_business_sunday_auto_unpay.sql 0154_market_quick_filters.sql 0155_market_chat_context.sql 0156_ad_business_kassa_card_payout.sql 0157_ad_business_month_taken.sql 0158_ad_business_pay_bonus_kind.sql 0159_site_logo_splash_day.sql 0160_text_filter.sql 0161_account_delete_erase.sql 0162_ad_business_pay_owed_salary.sql)

if [[ "$DB" != *test* ]]; then echo "Refusing: TEST_DB must contain 'test'"; exit 2; fi

"${PSQL[@]}" -d postgres -c "drop database if exists $DB" -c "create database $DB"
"${PSQL[@]}" -d "$DB" -f "$HERE/00_supabase_stub.sql" 2>/dev/null

for f in "$MIG"/0*.sql; do
  n="$(basename "$f" | cut -c1-4)"
  [[ "$n" > "0017" ]] && continue
  "${PSQL[@]}" -d "$DB" -f "$f" >/dev/null
done
echo "applied 0001–0017"
"${PSQL[@]}" -d "$DB" -f "$HERE/10_fixtures.sql" >/dev/null
"${PSQL[@]}" -d "$DB" -f "$HERE/15_test_helpers.sql" >/dev/null

if [[ "$MODE" == "before" ]]; then
  "${PSQL[@]}" -d "$DB" -f "$HERE/20_package1_before.sql" >/dev/null
  exit 0
fi

snapshot() {  # $1 = label : row count + md5 of every public table
  "${PSQL[@]}" -d "$DB" -c "
    create table if not exists tests.snap (label text, tbl text, n bigint, h text);
    do \$\$ declare t text; begin
      for t in select tablename from pg_tables where schemaname = 'public' order by 1 loop
        execute format('insert into tests.snap select %L, %L, count(*), md5(coalesce(string_agg(jsonb_strip_nulls(to_jsonb(x) - case when %L = ''ad_orders'' then array[''title'',''image_url'',''destination_type'',''destination_url'',''target_countries'',''route_from'',''route_to'',''order_no'',''service_id'',''template_id'',''creative'',''starts_on'',''receipt_path'',''receipt_uploaded_at'',''reviewed_at'',''ad_starts_at'',''ad_ends_at'']::text[] when %L = ''ads'' then array[''destination_type'',''destination_url'',''target_countries'',''route_from'',''route_to'',''creative'',''priority'']::text[] when %L = ''service_providers'' then array[''is_pro'',''status'',''updated_at'']::text[] when %L = ''ad_templates'' then array[''audience'']::text[] when %L = ''users'' then array[''activities'',''phone_hidden'']::text[] when %L = ''cargo'' then array[''pay_cash_on'',''pay_on_delivery'',''pay_bank_on'',''load_size'',''groupage'',''image_urls'',''is_paused'']::text[] when %L in (''messages'', ''group_messages'') then array[''deleted_silent'']::text[] else array[]::text[] end)::text, ''|'' order by x::text), '''')) from public.%I x where (to_jsonb(x)->>''id'') is null or (to_jsonb(x)->>''id'') not in (''d5'',''d15'',''d30'',''advertising'',''tarp_repair'',''spare_parts'',''shop_new'',''shop_used'',''shop_engine'',''shop_electric'',''shop_tyres'',''shop_oils'',''shop_accessories'',''shop_other'')', '$1', t, t, t, t, t, t, t, t, t);
      end loop; end \$\$;"
}
compare() {  # $1 $2 = labels
  "${PSQL[@]}" -d "$DB" -c "
    do \$\$ declare d text; begin
      select string_agg(coalesce(a.tbl, b.tbl), ', ') into d
      from (select * from tests.snap where label = '$1') a
      full join (select * from tests.snap where label = '$2') b using (tbl)
      where (a.tbl is not null and (a.h is distinct from b.h or a.n is distinct from b.n))
         -- new settings tables a migration fills with defaults (no user data)
         or (a.tbl is null and b.n > 0 and b.tbl not in ('market_vip_plans', 'cargo_feed_settings', 'cargo_vip_plans', 'market_promo_plans', 'cargo_promo_plans', 'site_settings', 'job_specialties', 'job_skills', 'night_theme_state', 'tirpark_hero', 'place_promo_plans', 'verified_plans', 'adbiz_companies', 'adbiz_month_import', 'adbiz_month_targets', 'ui_style_state', 'blocked_words'));
      if d is not null then raise exception 'DATA CHANGED ($1 -> $2) in: %', d; end if;
      raise warning 'data preservation $1 -> $2: all % public tables identical',
        (select count(*) from tests.snap where label = '$1');
    end \$\$;"
}
apply_new() {
  for m in "${NEW[@]}"; do
    echo "apply $m"
    "${PSQL[@]}" -d "$DB" -1 -f "$MIG/$m"
  done
}
suites() {
  "${PSQL[@]}" -d "$DB" -f "$HERE/30_package1_after.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/40_package1b_after.sql" >/dev/null
  # 60/61 tested the 0021/0022 free-layout flow, superseded by 0023 (kept for history).
  "${PSQL[@]}" -d "$DB" -f "$HERE/62_ads_v2_flow.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/63_ads_admin_edit.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/64_ads_feed_layout.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/65_ads_order.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/66_services_pro.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/67_service_ads.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/68_wa_verify_poc.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/69_profile_catalog_delete.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/70_own_ad_background.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/71_ads_arial_font.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/72_autofix.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/73_catalog_reorder.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/74_service_category_tarp.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/75_finance.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -v mig38="$MIG/0038_ad_template_audience_fn.sql" -f "$HERE/76_ad_template_audience_fn.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -v mig39="$MIG/0039_user_activities.sql" -f "$HERE/77_user_activities.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/78_market.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -v mig41="$MIG/0041_market_autopublish.sql" -f "$HERE/79_market_autopublish.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/80_autofix_cleanup.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/81_service_category_spare_parts.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/82_market_hero_vip.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/83_founder_protection.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/84_cargo_payment_terms.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/85_cargo_payment_choices.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/86_founder_silent_delete.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/87_page_banners.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/88_page_banner_text_toggle.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/89_page_banner_focus.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/90_page_banner_zoom.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/91_market_exact_location.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/92_market_vip_test_activates.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/93_cargo_categories.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/94_finish_service_ads.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/95_cargo_pictures_favorites.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/96_cargo_vip_rows.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/97_cargo_photos_contact.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/98_cargo_active.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/99_cargo_vip_buy.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/100_cargo_new_types.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/101_market_catalog.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/102_market_truck_options.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/103_market_promotions.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/104_cargo_promotions.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/105_site_access.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/106_job_center.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/107_job_vacancy_wizard.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/108_job_vacancy_delete.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/109_job_forms.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/110_job_schedules.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/111_user_birth_date.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/112_user_age_public.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/113_night_theme.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/114_rls_coverage.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/115_tir_parks.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/116_tir_park_reviews_photos.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/117_tir_park_booking.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/118_tir_park_direct_payment.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/119_tir_park_booking_card.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/120_tir_park_booking_plate.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/121_admin_purge.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/122_admin_purge_tir_parks.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/123_tir_park_receipt_notice.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/124_tir_park_owner_panel.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/125_tir_park_workers.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/126_tir_park_worker_approval.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/127_tir_park_worker_admin.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/128_tir_park_stay_rate_follow.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/129_tir_park_capacity_fix.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/130_tir_park_booking_plates.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/131_place_promotions.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/132_tir_park_income.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/133_place_promo_activate.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/134_profile_covers.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/135_service_shop_profile.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/136_services_publish_without_admin.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/137_no_admin_approval.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/138_service_chat_context.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/139_premium_places.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/140_place_premium_places.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/141_verified_account.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/142_verified_badge_everywhere.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/143_user_favorites.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/144_guest_browsing.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/145_shops_banner.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/146_cargo_feed_pages.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/147_ad_business.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/148_ad_business_day_expenses.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/149_ad_business_auto_close.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/150_ad_business_texts_card.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/151_ad_business_result_texts.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/152_ad_business_delete_day_months.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/153_ad_business_month_import.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/154_osm_truck_parks.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/155_empty_truck_ads.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/156_deleted_user_ads.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/157_support_reports.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/158_web_push.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/159_phone_hidden_gender.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/160_phone_hidden_chief_admin.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/161_site_logos.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/162_promote_any_ad.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/163_ad_business_company_delete.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/164_hidden_phone_hides_email.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/165_notice_center.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/166_fleet.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/167_fleet_driver_invite.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/168_ad_business_worker_fix.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/169_ad_business_month_target.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/170_ad_business_totals_check.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/171_login_allowlist.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/172_user_blocks.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/173_ui_style.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/174_ad_business_month_example.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/175_startup_animation.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/176_market_item_condition.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/177_market_barter_credit_volume.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/178_ad_business_debts.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/179_ad_business_notices.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/180_ad_business_salary_kassa.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/181_ad_business_kassa_owed_reopen.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/182_ad_business_salary_bonus.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/183_ad_business_admin_bonus.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/184_ad_business_admin_bonus_edit.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/185_ad_business_sunday_auto_unpay.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/186_market_quick_filters.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/187_market_chat_context.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/188_ad_business_kassa_card_payout.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/189_ad_business_month_taken.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/190_ad_business_pay_bonus_kind.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/191_site_logo_splash_day.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/192_text_filter.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/193_account_erase.sql" >/dev/null
  "${PSQL[@]}" -d "$DB" -f "$HERE/194_ad_business_pay_owed_salary.sql" >/dev/null
  PGOPTIONS="-c client_min_messages=notice" "${PSQL[@]}" -d "$DB" -f "$HERE/../messaging_audit_test.sql" 2>&1 \
    | grep -E "ALL MESSAGING|FAILED|ERROR" | sed 's/^/messaging_audit_test: /'
}

# tests.check() only warns "FAIL  …" and psql still ends well, so the output is
# read: one failed check in any suite = this script fails (CI goes red).
suites_checked() {
  local log; log="$(mktemp)"
  suites 2>&1 | tee "$log"
  if grep -qE "WARNING:  FAIL  |messaging_audit_test: .*(FAILED|ERROR)" "$log"; then
    echo "SQL SUITES FAILED:"
    grep -E "WARNING:  FAIL  |messaging_audit_test: .*(FAILED|ERROR)" "$log" | sed 's|^psql:.*/||'
    rm -f "$log"
    exit 1
  fi
  echo "SQL suites: $(grep -c "WARNING:  PASS  " "$log") checks passed, 0 failed"
  rm -f "$log"
}

snapshot pre
apply_new
snapshot post
compare pre post
suites_checked
echo "re-apply (idempotency)"
apply_new
snapshot post2
compare pre post2
suites_checked

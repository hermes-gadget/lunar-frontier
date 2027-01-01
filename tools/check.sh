#!/usr/bin/env bash
# Headless regressions use empty, unique profiles. Graphical replays are separate.
set -euo pipefail
cd "$(dirname "$0")/.."
run_trial() {
    local trial="$1"
    shift
    local log status=0
    log="$(mktemp "${TMPDIR:-/tmp}/lunar-test-XXXXXXXX")"
    printf '\n• %s\n' "$trial"
    local profile prefix=lf-replay
    if [[ "$trial" == "options" ]]; then
        prefix=lf-option-test
        set -- --scratch-options
    elif [[ "$trial" == "frontier/objectives" ]]; then
        set -- "$@" --fresh --large --matrix --plates
    fi
    profile="$(mktemp -d "${TMPDIR:-/tmp}/$prefix-XXXXXXXX")"
    LF_PROFILE="$profile" tools/lf --headless --single-threaded-scene --fixed-fps 60 \
        --disable-render-loop -s "tests/$trial.gd" -- "$@" >"$log" 2>&1 || status=$?
    if ((status)) || [[ ! -s "$log" ]] || grep -Eq '^(ERROR:|SCRIPT ERROR:|SHADER ERROR:|USER ERROR:|FATAL:|FAIL |ABORTED)|Leaked instance' "$log"; then
        cat "$log"
        printf 'Check failed. Profile is %s\nLog is %s\n' "$profile" "$log" >&2
        exit 1
    fi
    grep -E '^(WARNING|    at:)' "$log" || true
    tail -n 2 "$log"
    if [[ "${LF_KEEP_TEST_FILES:-0}" == 1 ]]; then
        printf 'Kept profile %s and log %s\n' "$profile" "$log"
    else
        rm -r -- "$profile"
        rm -- "$log"
    fi
}
frontier=(
    frontier/bootstrap frontier/manifest frontier/posture frontier/pack_clearance frontier/ankle_steps frontier/geo frontier/earth_edges frontier/hab_layout frontier/hab_pressure frontier/hab_model frontier/landing_piles
    frontier/industry_catalog frontier/industry frontier/industry_view frontier/industry_detail
    frontier/industry_screen frontier/grid_cost frontier/load_rules frontier/rules_panel frontier/transit
    frontier/port frontier/harrier_plate frontier/service_watch frontier/flight_checklist frontier/service_trials frontier/surface_service frontier/flight_shift frontier/flight_views
    frontier/objective_prints frontier/objectives
    frontier/first_light frontier/touchdown frontier/flight_pack frontier/pack_binding frontier/field_run frontier/catalogue frontier/interface frontier/transactions frontier/craft_tick
    frontier/refit frontier/refit_station frontier/factory_scale frontier/pressure_grids frontier/pressure_access frontier/lock_access
    frontier/handbook frontier/manual_lookup frontier/freight_prints
    frontier/hotbar_records frontier/named_hotbars frontier/hotbar_field frontier/field_shortcuts frontier/visual_choices
    frontier/room_services frontier/room_desk frontier/crew_dispatch frontier/berth_stock frontier/hold_slots frontier/common_room frontier/survey_prints
    frontier/field_drawings frontier/placement_height frontier/site_instruments frontier/array_station frontier/relay_access
    frontier/daywear_rig frontier/daywear frontier/specialist_station frontier/observations frontier/transit_view frontier/rover_order
    frontier/daylight frontier/batch_orders frontier/queue_moves frontier/sampler_rig frontier/sampler_run frontier/outcrop_view frontier/control_room
    frontier/polar_light frontier/industry_finish frontier/field_optics frontier/kestrel_service frontier/pressure_fittings
    frontier/celestial frontier/industry_life frontier/soil_zones frontier/exterior_optics frontier/field_lens frontier/lock_atmosphere diagnostics/photo_mode
    kestrel_finish/exposure kestrel_finish/inspection frontier/press_links frontier/secondary_fallback frontier/pressure_history frontier/module_screen frontier/deck_contacts
    frontier/clasts frontier/shore_power frontier/crew_lift frontier/commission frontier/hearth_ledger frontier/seal_console frontier/return_walk
    frontier/interiors frontier/interiors_catalogue frontier/ice_grade frontier/jack_arc frontier/tyre_contacts frontier/lettering frontier/housing frontier/restart_bank
    frontier/cavern frontier/earth_access frontier/earth_rim frontier/gallery_chart frontier/route_changes frontier/cabin_routes frontier/line_fit frontier/rack frontier/collect frontier/track_log frontier/clearance
    frontier/districts frontier/tern_power frontier/drive_stretch frontier/mix_stress frontier/roadheader frontier/rail_blocks frontier/through_rail frontier/rail_local frontier/region_atlas frontier/rail_review frontier/mole_art
    frontier/return_freight frontier/road_clearance frontier/return_route frontier/freight_goal
    frontier/hopper frontier/hopper_run frontier/specimens frontier/lithology frontier/contact frontier/industrial_power frontier/drain frontier/case_salvage
    frontier/borer_art frontier/port_access frontier/supply_trace frontier/drawbar frontier/tow frontier/starting_recipe
    frontier/field_dial frontier/quick_build frontier/design_prints frontier/queue_relief frontier/field_console frontier/survey_channel
    frontier/mining_equipment
    frontier/field_journal frontier/visor_prompt frontier/hearth_entry frontier/craft_sources frontier/work_order frontier/factory_faults frontier/line_diagram
    frontier/relocation frontier/move_controls frontier/staged_plans frontier/alignment frontier/outline_controls frontier/site_surveys frontier/survey_controls frontier/copy_controls
    frontier/forecast_parts frontier/order_branches frontier/mission_orders frontier/orders_compact frontier/belt_preview frontier/bill_scanner
    frontier/panel_metrics frontier/visor_bearings frontier/atlas_focus frontier/build_materials frontier/build_groups frontier/craft_bench_layout
    frontier/pack_review frontier/continuity_extra frontier/order_accounting frontier/manual_routes frontier/press_operation frontier/power_instrument
    frontier/miner_instruments frontier/service_routes frontier/valve_readout
    frontier/freight_instruments frontier/launch_readiness frontier/habitat_section frontier/habitat_views frontier/research_plate
    frontier/shift_alerts frontier/rail_hold frontier/room_network settings/focus
    frontier/frost frontier/oxygen_orders frontier/oxygen_plant frontier/survival
    frontier/thermal_plant frontier/industry_automation frontier/production_meter frontier/shop_floor frontier/regional frontier/core_trip frontier/district_energy frontier/town_supply frontier/regional_works
    frontier/wayfarer frontier/range_kit frontier/morrow frontier/sable
    frontier/stock_claims frontier/ingredient_access frontier/town_guidance frontier/relief_guidance
    frontier/shipworks frontier/spaceway frontier/deployment frontier/carrier_faults frontier/crossing
    frontier/orbital_request frontier/voyage_parts frontier/voyage_integrity frontier/odyssey frontier/legacy_projects frontier/legacy_menu frontier/mars_ship frontier/campus frontier/closed_loop frontier/harrier_claim frontier/sandbox_flights
    frontier/attachment frontier/spin frontier/rotor frontier/trade frontier/watch_motion frontier/orbital_watch
    frontier/settle_cairn frontier/ring_life frontier/endurance
    frontier/section_service frontier/investigations
    frontier/plan_methods frontier/parts_staging frontier/telemetry frontier/district_watch frontier/neighbourhood frontier/civic_plans frontier/public_deck frontier/town_capacity frontier/relief_chain frontier/freight_policy
    frontier/air_controls
    frontier/service_projection
    frontier/console_matrix frontier/order_routes frontier/parallel_work frontier/haul frontier/orbital_bill frontier/survey_equipment
    frontier/exposure_ui
    frontier/service_manual
    frontier/air_transfer
    frontier/probe_readouts frontier/holds frontier/hold_desk frontier/mixed_cargo frontier/payload frontier/benchmark_reference)
if [[ "${1:-}" == "--frontier" ]]; then
    set -- "${frontier[@]}"
elif (($#==0)); then
    set -- relief cables/geometry cables/clearance cables/fan shadows/horizon shadows/relief luminaires/rig structures eva crew/rig crew/contacts crew/channel hands/rig hands/driver boots/fit kestrel_finish/rig vehicles/drive vehicles/obstruction vehicles/payload vehicles/switchback vehicles/polar weighbridge/reading weighbridge/transfer input/construction input/horizon input/observer instruments/rig orbit/rig plume/rig coupler/rig guides/rig guides/routes guides/service footings/geometry soil/rig flight_loading/rig flight_loading/sound field_generator/rig field_generator/grid iris/rig iris/thermodynamics iris/grid relics/rig options settings/display settings/access profiling/record power_review/alignment power_review/panel power_review/balance power_review/shift sim/grid sim/surplus sim/outage sim/orbital meridian/receiver_test sim/generators sim/shore sim/recipes sim/yard sim/veins \
        commissions/monitor commissions/works commissions/postflight commissions/gallery condition/monitor condition/workshop range/survey range/checkout range/map visual/terrace intake/road intake/policy intake/console sim/feed sim/turnout sim/overpass sim/bill sim/methods sim/work_orders sim/receipts sim/docking visual/delivery_radius sim/long_shadow sim/handoff sim/provisions sim/airlock routes/history routes/recon routes/survey routes/region routes/dispatch visual/works visual/mixed_input visual/mirrors visual/yoke visual/approach visual/vault visual/systems visual/descent visual/flight visual/footprints visual/eva_suit visual/sunwalk visual/reader visual/panels visual/menu_focus visual/prospect visual/pack visual/continuity visual/quarters \
        visual/watch_floor visual/tern visual/harbor visual/roadboard visual/turning visual/road_notes visual/apron visual/flight_deck visual/finish_line visual/boarding visual/first_light visual/first_order visual/parcels visual/map visual/power visual/surplus visual/iris visual/meridian visual/splitter visual/footings visual/overpass
    set -- "$@" "${frontier[@]}"
fi
for trial in "$@"; do
    run_trial "$trial" --preview
done

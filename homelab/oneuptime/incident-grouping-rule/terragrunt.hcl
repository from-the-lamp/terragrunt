include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "${get_repo_root()}/_modules/oneuptime/incident_grouping_rule"
}

locals {
  common_settings = read_terragrunt_config("${get_repo_root()}/root.hcl")
  modules_url     = local.common_settings.locals.private_modules_base_url
  module_dir      = "oneuptime/incident_grouping_rule"
  module_version  = "0.1.0"
}

include "oneuptime_provider" {
  path = "${get_repo_root()}/_common/oneuptime/provider.hcl"
}

inputs = {
  name        = "Alertmanager recurrence"
  description = "Groups critical Alertmanager incidents of the same title (alertname + cluster) arriving within 30 minutes of each other into one episode, and reopens a recently resolved episode instead of opening a fresh one when the same problem recurs within 4 hours."

  monitor_names           = ["Alertmanager"]
  incident_severity_names = ["Critical Incident"]

  group_by_incident_title = true

  enable_time_window  = true
  time_window_minutes = 30

  enable_reopen_window  = true
  reopen_window_minutes = 240

  enable_inactivity_timeout  = true
  inactivity_timeout_minutes = 60

  enable_resolve_delay  = true
  resolve_delay_minutes = 5

  episode_title_template       = "{{incidentTitle}}"
  episode_description_template = "{{incidentDescription}}"
}

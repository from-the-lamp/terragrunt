include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "${get_repo_root()}/.modules/oneuptime/alert_grouping_rule"
}

locals {
  common_settings = read_terragrunt_config("${get_repo_root()}/root.hcl")
  modules_url     = local.common_settings.locals.private_modules_base_url
  module_dir      = "oneuptime/alert_grouping_rule"
  module_version  = "0.1.0"
}

include "oneuptime_provider" {
  path = "${get_repo_root()}/.common/oneuptime/provider.hcl"
}

inputs = {
  name        = "Alertmanager storm"
  description = "Groups a burst of different Alertmanager warning alerts arriving within 10 minutes of each other into one episode, instead of one alert per Alertmanager fingerprint."

  monitor_names        = ["Alertmanager"]
  alert_severity_names = ["Warning"]

  group_by_alert_title = false

  enable_time_window  = true
  time_window_minutes = 10

  enable_inactivity_timeout  = true
  inactivity_timeout_minutes = 15

  enable_resolve_delay  = true
  resolve_delay_minutes = 5

  episode_title_template       = "Alert storm: {{alertTitle}} and related alerts"
  episode_description_template = "{{alertDescription}}"
}

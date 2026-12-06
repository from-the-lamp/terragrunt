include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "common" {
  path = "${get_repo_root()}/.common/oracle/nsg.hcl"
}

locals {
  environment_vars = read_terragrunt_config(find_in_parent_folders("cluster.hcl"))
  env              = local.environment_vars.locals.environment
}

dependency "vcn" {
  config_path                             = "${dirname(find_in_parent_folders("cluster.hcl"))}/oracle/vcn"
  mock_outputs_allowed_terraform_commands = ["plan", "validate", "output", "init", "destroy"]
  mock_outputs = {
    vcn_id   = "fake-id"
    vcn_cidr = "fake-cidr"
  }
}

inputs = {
  vcn_id       = dependency.vcn.outputs.vcn_id
  source       = dependency.vcn.outputs.vcn_cidr
  display_name = "icmp"
  protocol     = 1
}

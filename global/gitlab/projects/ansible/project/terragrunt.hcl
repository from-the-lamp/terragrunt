include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "common" {
  path = "${get_repo_root()}/.common/gitlab/project.hcl"
}

inputs = {
  namespace_path = "from-the-lamp/infra"
  name           = "ansible"
  description    = "Ansible automation for from-the-lamp infra"
}

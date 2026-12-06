include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "common" {
  path = "${get_repo_root()}/.common/talos/argocd_bootstrap.hcl"
}

inputs = {
  name = "the-lamp-projects"
  path = "projects-the-lamp"
}

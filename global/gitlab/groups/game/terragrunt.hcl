include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "common" {
  path = "${get_repo_root()}/.common/gitlab/group.hcl"
}

inputs = {
  parent_path      = "from-the-lamp"
  name             = "game"
  description      = "Games - from-the-lamp"
  visibility_level = "private"
}

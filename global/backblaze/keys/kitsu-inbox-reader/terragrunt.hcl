include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "common" {
  path = "${get_repo_root()}/.common/backblaze/application_key.hcl"
}

inputs = {
  key_name          = "kitsu-inbox-reader"
  bucket_name       = "from-the-lamp"
  name_prefix       = "kitsu/in/"
  capabilities      = ["listFiles", "readFiles"]
  vault_secret_path = "kitsu-inbox"
}

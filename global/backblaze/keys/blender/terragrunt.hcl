include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "common" {
  path = "${get_repo_root()}/.common/backblaze/application_key.hcl"
}

inputs = {
  key_name          = "blender"
  bucket_name       = "from-the-lamp"
  name_prefix       = "blender/"
  capabilities      = ["listFiles", "readFiles", "writeFiles", "deleteFiles"]
  vault_secret_path = "blender-s3"
}

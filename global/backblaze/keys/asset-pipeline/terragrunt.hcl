include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "common" {
  path = "${get_repo_root()}/.common/backblaze/application_key.hcl"
}

inputs = {
  key_name          = "asset-pipeline"
  bucket_name       = "from-the-lamp"
  name_prefix       = "assets/"
  capabilities      = ["listFiles", "readFiles", "writeFiles", "deleteFiles"]
  vault_secret_path = "asset-pipeline-s3"
}

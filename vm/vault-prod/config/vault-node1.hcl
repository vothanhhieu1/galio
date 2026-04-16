ui            = true
disable_mlock = false

storage "raft" {
  path    = "/vault/data"
  node_id = "vault-prod-01"

  retry_join {
    leader_api_addr = "http://10.0.6.11:8200"
  }
}

listener "tcp" {
  address     = "0.0.0.0:8200"
  tls_disable = true   # TLS terminated at cloud LB in prod
}

seal "awskms" {
  region     = "ap-southeast-1"
  kms_key_id = "CHANGE_TO_KMS_KEY_ARN"
}

api_addr     = "http://10.0.6.10:8200"
cluster_addr = "http://10.0.6.10:8201"

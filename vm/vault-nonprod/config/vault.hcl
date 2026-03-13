ui            = true
disable_mlock = false

storage "raft" {
  path    = "/vault/data"
  node_id = "vault-nonprod-01"
}

listener "tcp" {
  address     = "0.0.0.0:8200"
  tls_disable = true   # non-prod: TLS terminated at LB or internal only
}

api_addr     = "http://10.106.5.236:8200"
cluster_addr = "http://10.106.5.236:8201"

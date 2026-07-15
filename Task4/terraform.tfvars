cloud_id  = "b1gm3XXXXXXXX"
folder_id = "b1gns45rXXXXXXXXXX"

project_name = "future20"
environment  = "demo"
zone         = "ru-central1-a"

public_subnet_cidr  = "10.20.0.0/24"
private_subnet_cidr = "10.20.10.0/24"
admin_cidrs         = ["87.116.0.0/32"]

ssh_public_key = "ssh-ed25519 AAAAC3NzaC1lZDXXXXXXXXXXXXXXXX future20"

portal_instance_count = 2
portal_cores          = 2
portal_memory_gb      = 4
core_fraction         = 50
boot_disk_size_gb     = 20
data_disk_size_gb     = 50
disk_type             = "network-ssd"
data_disk_type        = "network-hdd"
application_port      = 8080
preemptible           = false

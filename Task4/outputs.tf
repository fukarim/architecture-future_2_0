output "network_id" {
  description = "Created VPC network ID."
  value       = yandex_vpc_network.main.id
}

output "private_subnet_id" {
  description = "Private subnet used by portal VMs."
  value       = yandex_vpc_subnet.private.id
}

output "portal_private_ips" {
  description = "Private addresses of portal VMs."
  value       = yandex_compute_instance.portal[*].network_interface[0].ip_address
}

output "bastion_public_ip" {
  description = "Public address for controlled SSH access."
  value       = yandex_compute_instance.bastion.network_interface[0].nat_ip_address
}

output "load_balancer_public_ip" {
  description = "Public address of the network load balancer."
  value = one(flatten([
    for listener in yandex_lb_network_load_balancer.portal.listener : [
      for address in listener.external_address_spec : address.address
    ]
  ]))
}

output "portal_data_disk_ids" {
  description = "IDs of separate data disks."
  value       = yandex_compute_disk.portal_data[*].id
}

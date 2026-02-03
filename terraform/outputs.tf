output "vm_ips" {
  description = "IP-адреса созданных виртуальных машин"
  value = {
    for vm in vcd_vapp_vm.vcloud_vm :
    vm.name => [
      for network in vm.network :
      {
        network_name = network.name
        ip_address   = network.ip
        is_primary   = network.is_primary
        adapter_type = network.adapter_type
      }
    ]
  }
}

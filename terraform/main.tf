resource "vcd_vapp" "vcloud_vapp" {
  name        = var.vapp_name
  description = var.vapp_description
  org         = var.connect["organization"]
  vdc         = var.connect["data_center"]
}

data "vcd_catalog" "org_catalog" {
  org  = var.catalog_org
  name = var.catalog_name
}

data "vcd_catalog_vapp_template" "vcloud_template" {
  org        = vcd_vapp.vcloud_vapp.org
  catalog_id = data.vcd_catalog.org_catalog.id
  name       = var.vm_template
}

data "vcd_edgegateway" "existing" {
  org  = var.connect["organization"]
  vdc  = var.connect["data_center"]
  name = var.edge_gateway_name
}

data "vcd_network_routed" "existing_network" {
  org  = var.connect["organization"]
  vdc  = var.connect["data_center"]
  name = "service_net16"
}

data "vcd_lb_service_monitor" "https_monitor" {
  org          = var.connect["organization"]
  vdc          = var.connect["data_center"]
  edge_gateway = data.vcd_edgegateway.existing.name
  name         = "default_https_monitor"
}

data "vcd_lb_virtual_server" "simpleone_https" {
  org          = var.connect["organization"]
  vdc          = var.connect["data_center"]
  edge_gateway = data.vcd_edgegateway.existing.name
  name         = "simpleone-https"
}

resource "vcd_network_routed" "vapp_network" {
  org         = var.connect["organization"]
  vdc         = var.connect["data_center"]
  name        = "${var.vapp_name}_net"
  description = "Routed network for ${var.vapp_name}"

  edge_gateway = data.vcd_edgegateway.existing.name
  gateway      = cidrhost(var.network_cidr, 1)
  netmask      = cidrnetmask(var.network_cidr)
  dns1         = "8.8.8.8" # ЗАМЕНИТЬ ДЛЯ ПРОДА

  static_ip_pool {
    start_address = cidrhost(var.network_cidr, 10)
    end_address   = cidrhost(var.network_cidr, 12)
  }
}

resource "vcd_vapp_org_network" "new_network" {
  org              = var.connect["organization"]
  vdc              = var.connect["data_center"]
  vapp_name        = vcd_vapp.vcloud_vapp.name
  org_network_name = vcd_network_routed.vapp_network.name

  depends_on = [vcd_network_routed.vapp_network, vcd_vapp.vcloud_vapp]
}

resource "vcd_vapp_org_network" "existing_network" {
  org              = var.connect["organization"]
  vdc              = var.connect["data_center"]
  vapp_name        = vcd_vapp.vcloud_vapp.name
  org_network_name = data.vcd_network_routed.existing_network.name

  depends_on = [vcd_vapp.vcloud_vapp]
}

resource "null_resource" "network_delay" {
  depends_on = [vcd_vapp_org_network.new_network, vcd_vapp_org_network.existing_network]

  provisioner "local-exec" {
    command = "sleep 30"
  }
}

resource "vcd_vapp_vm" "vcloud_vm" {
  vapp_name = vcd_vapp.vcloud_vapp.name
  org       = var.connect["organization"]
  vdc       = var.connect["data_center"]
  count     = length(var.vm_name_prefixes)
  name = format("%s%s.simpleone.ru",
    var.vm_name_prefixes[count.index],
    var.vm_name_prefixes[count.index] != "" ? "-${var.vapp_name}" : var.vapp_name
  )
  computer_name = format("%s%s.simpleone.ru",
    var.vm_name_prefixes[count.index],
    var.vm_name_prefixes[count.index] != "" ? "-${var.vapp_name}" : var.vapp_name
  )
  vapp_template_id = data.vcd_catalog_vapp_template.vcloud_template.id
  cpus             = var.vm_name_prefixes[count.index] == "" ? var.vm_cpu_prod : var.vm_cpu_nonprod
  memory           = (var.vm_name_prefixes[count.index] == "" ? var.vm_ram_prod : var.vm_ram_nonprod) * 1024
  power_on         = true

  override_template_disk {
    bus_type        = var.bus_type
    size_in_mb      = (var.vm_name_prefixes[count.index] == "" ? var.internal_disk_size_prod : var.internal_disk_size_nonprod) * 1024
    bus_number      = var.bus_number
    unit_number     = var.unit_number
    iops            = var.iops
    storage_profile = var.vm_storage_profile
  }

  customization {
    enabled                    = true
    allow_local_admin_password = true
    auto_generate_password     = var.auto_generate_password
    admin_password             = var.admin_passwd
  }

  guest_properties = {
    "guest.hostname" = format("%s%s.simpleone.ru",
      var.vm_name_prefixes[count.index],
      var.vm_name_prefixes[count.index] != "" ? "-${var.vapp_name}" : var.vapp_name
    )
  }

  network {
    type               = "org"
    name               = vcd_network_routed.vapp_network.name
    ip_allocation_mode = "MANUAL"
    ip                 = cidrhost(var.network_cidr, count.index + 10)
    adapter_type       = "VMXNET3"
    is_primary         = true
  }

  network {
    type               = "org"
    name               = data.vcd_network_routed.existing_network.name
    ip_allocation_mode = "POOL"
    adapter_type       = "VMXNET3"
    is_primary         = false
  }

  depends_on = [null_resource.network_delay]
}

resource "vcd_lb_server_pool" "vm_pools" {
  count = length(var.vm_name_prefixes)

  org          = var.connect["organization"]
  vdc          = var.connect["data_center"]
  edge_gateway = data.vcd_edgegateway.existing.name

  name = format("%s%s-pool",
    var.vm_name_prefixes[count.index],
    var.vm_name_prefixes[count.index] != "" ? "-${var.vapp_name}" : var.vapp_name
  )

  algorithm           = "round-robin"
  monitor_id          = data.vcd_lb_service_monitor.https_monitor.id
  enable_transparency = true

  member {
    condition = "enabled"
    name = format("%s%s",
      var.vm_name_prefixes[count.index],
      var.vm_name_prefixes[count.index] != "" ? "-${var.vapp_name}" : var.vapp_name
    )
    ip_address      = vcd_vapp_vm.vcloud_vm[count.index].network[0].ip
    port            = 443
    monitor_port    = 443
    weight          = 1
    min_connections = 0
    max_connections = 0
  }

  depends_on = [vcd_vapp_vm.vcloud_vm]
}

resource "vcd_lb_app_rule" "vm_app_rules" {
  count = length(var.vm_name_prefixes)

  org          = var.connect["organization"]
  vdc          = var.connect["data_center"]
  edge_gateway = data.vcd_edgegateway.existing.name

  name = format("host_%s%s.simpleone.ru",
    var.vm_name_prefixes[count.index],
    var.vm_name_prefixes[count.index] != "" ? "-${var.vapp_name}" : var.vapp_name
  )

  script = <<EOF
acl host_${vcd_vapp_vm.vcloud_vm[count.index].name} hdr(host) -i ${vcd_vapp_vm.vcloud_vm[count.index].name} & s3-${vcd_vapp_vm.vcloud_vm[count.index].name}
use_backend ${vcd_lb_server_pool.vm_pools[count.index].name} if host_${vcd_vapp_vm.vcloud_vm[count.index].name}
EOF

  depends_on = [vcd_lb_server_pool.vm_pools]
}

resource "vcd_lb_virtual_server" "simpleone_https" {
  org          = var.connect["organization"]
  vdc          = var.connect["data_center"]
  edge_gateway = data.vcd_edgegateway.existing.name

  name       = data.vcd_lb_virtual_server.simpleone_https.name
  ip_address = data.vcd_lb_virtual_server.simpleone_https.ip_address
  protocol   = data.vcd_lb_virtual_server.simpleone_https.protocol
  port       = data.vcd_lb_virtual_server.simpleone_https.port

  server_pool_id        = data.vcd_lb_virtual_server.simpleone_https.server_pool_id
  connection_limit      = data.vcd_lb_virtual_server.simpleone_https.connection_limit
  connection_rate_limit = data.vcd_lb_virtual_server.simpleone_https.connection_rate_limit
  app_profile_id        = data.vcd_lb_virtual_server.simpleone_https.app_profile_id

  app_rule_ids = concat(
    data.vcd_lb_virtual_server.simpleone_https.app_rule_ids,
    vcd_lb_app_rule.vm_app_rules[*].id
  )

  depends_on = [vcd_lb_app_rule.vm_app_rules]
}

resource "vcd_nsxv_snat" "outbound_snat" {
  org                = var.connect["organization"]
  vdc                = var.connect["data_center"]
  edge_gateway       = data.vcd_edgegateway.existing.name
  network_name       = vcd_network_routed.vapp_network.name
  network_type       = "org"
  original_address   = "${vcd_network_routed.vapp_network.gateway}/${split("/", var.network_cidr)[1]}"
  translated_address = var.snat_translated_address
  description        = "SNAT for ${var.vapp_name}"
}

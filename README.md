Prerequisites
This infrastructure is managed with Terraform

Ensure Terraform is installed on your system

Deployment Steps
Initialize Terraform


terraform init
Import Existing Load Balancer Virtual Server


terraform import vcd_lb_virtual_server.simpleone_https "terraform_test.terraform_test-vDC.terraform_test-edge.simpleone-https"
Apply Infrastructure Changes


terraform apply -var="vapp_name=<client_name>" -var="network_cidr=<free_net>"
Replace placeholders with actual values:

<client_name> - Your specific vApp name

<free_net> - Available network CIDR block
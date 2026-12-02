# Step 10: vm-notes runs notes-api with the id-notes-api identity.

module "vm" {
  source = "../../modules/linux-vm"

  resource_group_name = data.azurerm_resource_group.workload.name
  location            = var.location
  subnet_id           = module.network.app_subnet_id
  ssh_public_key      = file(pathexpand(var.ssh_public_key_path))
  identity_ids        = [module.workload_identity.ids["id-notes-api"]]
  tags                = var.tags

  custom_data = templatefile("${path.module}/cloud-init.yaml.tftpl", {
    app_py           = filebase64("${path.module}/../../app/notes-api/app.py")
    requirements_txt = filebase64("${path.module}/../../app/notes-api/requirements.txt")
    smoke_test_py    = filebase64("${path.module}/../../app/notes-api/smoke_test.py")
    client_id        = module.workload_identity.client_ids["id-notes-api"]
    key_vault_uri    = module.key_vault.vault_uri
  })

  # cloud-init needs the NAT gateway at first boot, and the app needs its roles.
  depends_on = [module.network, azurerm_role_assignment.api_blob, azurerm_role_assignment.api_secret]
}

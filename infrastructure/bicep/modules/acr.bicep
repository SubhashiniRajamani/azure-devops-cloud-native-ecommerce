
targetScope = 'resourceGroup'

@description('Container Registry name')
param name string

@description('Azure deployment region')
param location string = resourceGroup().location

@description('Container Registry pricing tier')
@allowed([
  'Basic'
  'Standard'
  'Premium'
])
param sku string = 'Basic'

@description('Resource tags')
param tags object = {}

resource acr 'Microsoft.ContainerRegistry/registries@2023-07-01' = {
  name: name
  location: location
  sku: {
    name: sku
  }
  properties: {
    adminUserEnabled: false
    publicNetworkAccess: 'Enabled'
  }
  tags: tags
}

output acrName string = acr.name
output loginServer string = acr.properties.loginServer
output acrId string = acr.id

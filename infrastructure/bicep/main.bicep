
targetScope = 'subscription'

param location string = 'eastus'

param resourceGroupName string = 'rg-cloudcart-bicep-demo'

param registryName string = 'acrcloudcartbicep20261230'

@description('Enable deployment of the optional container registry')
param deployRegistry bool = false

var commonTags = {
  Project: 'CloudCart'
  ManagedBy: 'Bicep'
  Environment: 'demo'
}

module resourceGroupModule './modules/resource-group.bicep' = {
  name: 'cloudcart-resource-group'
  params: {
    name: resourceGroupName
    location: location
    tags: commonTags
  }
}

module acrModule './modules/acr.bicep' = if (deployRegistry) {
  name: 'cloudcart-acr'
  scope: resourceGroup(resourceGroupName)
  params: {
    name: registryName
    location: location
    sku: 'Basic'
    tags: commonTags
  }
  dependsOn: [
    resourceGroupModule
  ]
}

output resourceGroupName string = resourceGroupModule.outputs.resourceGroupName

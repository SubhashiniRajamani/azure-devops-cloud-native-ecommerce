
targetScope = 'subscription'

@description('Resource group name')
param name string

@description('Azure deployment region')
param location string

@description('Resource tags')
param tags object = {}

resource rg 'Microsoft.Resources/resourceGroups@2021-04-01' = {
  name: name
  location: location
  tags: tags
}

output resourceGroupName string = rg.name
output resourceGroupId string = rg.id

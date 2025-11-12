using './storage-account.bicep'

// Development Environment Parameters
// Note: Provide a unique storage account name (3-24 chars, lowercase, numbers only)
param storageAccountName = 'stdemostorage202511an'
param environment = 'dev'
param location = 'eastus'
param skuName = 'Standard_LRS'
param accessTier = 'Hot'
param containerNames = ['uploads', 'processed', 'archive', 'logs']

// Data Protection Settings (relaxed for dev)
param enableBlobVersioning = true
param enableChangeFeed = false
param enableBlobRestore = false
param blobSoftDeleteRetentionDays = 7
param containerSoftDeleteRetentionDays = 7

// Lifecycle Management (faster for dev/testing)
param daysToMoveToCool = 7
param daysToMoveToArchive = 30
param daysToDeleteBlob = 90

// Security Settings
param minimumTlsVersion = 'TLS1_2'
param allowPublicNetworkAccess = true
param allowBlobPublicAccess = false
param allowCrossTenantReplication = false
param enableHierarchicalNamespace = false

// Monitoring (leave empty if no Log Analytics workspace available)
param logAnalyticsWorkspaceId = ''

// Tags
param tags = {
  Environment: 'Development'
  ManagedBy: 'Bicep'
  CostCenter: 'Engineering'
  Project: 'Demo Storage Infrastructure'
  Owner: 'DevOps Team'
  CreatedDate: '2025-10-30'
}

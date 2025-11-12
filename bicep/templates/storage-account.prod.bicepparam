using './storage-account.bicep'

// Production Environment Parameters
// Note: Provide a unique storage account name (3-24 chars, lowercase, numbers only)
param storageAccountName = 'stprodstorage202511an'
param environment = 'prod'
param location = 'eastus2'
param skuName = 'Standard_GZRS' // Geo-zone-redundant for production
param accessTier = 'Hot'
param containerNames = ['uploads', 'processed', 'archive', 'logs', 'backups']

// Data Protection Settings (strict for production)
param enableBlobVersioning = true
param enableChangeFeed = true
param enableBlobRestore = true
param blobSoftDeleteRetentionDays = 14
param containerSoftDeleteRetentionDays = 14

// Lifecycle Management (production retention policies)
param daysToMoveToCool = 30
param daysToMoveToArchive = 90
param daysToDeleteBlob = 365

// Security Settings
param minimumTlsVersion = 'TLS1_2'
param allowPublicNetworkAccess = false // Private endpoint only
param allowBlobPublicAccess = false
param allowCrossTenantReplication = false
param enableHierarchicalNamespace = false

// Monitoring (provide your Log Analytics workspace ID)
param logAnalyticsWorkspaceId = ''

// Tags
param tags = {
  Environment: 'Production'
  ManagedBy: 'Bicep'
  CostCenter: 'Operations'
  Project: 'Production Storage Infrastructure'
  Owner: 'Platform Team'
  Compliance: 'SOC2'
  DataClassification: 'Confidential'
  CreatedDate: '2025-10-30'
}

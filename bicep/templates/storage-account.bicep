/*
  Azure Storage Account with Blob Storage and Lifecycle Management
  
  Purpose:
    This Bicep template deploys a production-ready Azure Storage Account configured for blob storage 
    with lifecycle management policies, security best practices, monitoring, and compliance features.
  
  Prerequisites:
    - Azure subscription with appropriate permissions (Contributor or Owner role)
    - Resource group must exist before deployment
    - Log Analytics workspace (optional but recommended for diagnostics)
  
  Deployment Instructions:
    # Create resource group (if needed)
    az group create --name rg-storage-demo --location eastus
    
    # Validate template
    az deployment group validate \
      --resource-group rg-storage-demo \
      --template-file storage-account.bicep \
      --parameters environment=dev storageAccountName=mystorageacct001
    
    # Preview changes with what-if
    az deployment group what-if \
      --resource-group rg-storage-demo \
      --template-file storage-account.bicep \
      --parameters environment=dev storageAccountName=mystorageacct001
    
    # Deploy template
    az deployment group create \
      --resource-group rg-storage-demo \
      --template-file storage-account.bicep \
      --parameters environment=dev storageAccountName=mystorageacct001
  
  Parameter Examples:
    - storageAccountName: Must be globally unique, 3-24 chars, lowercase letters and numbers only
    - environment: dev, test, or prod (affects SKU and retention policies)
    - location: eastus, westus2, etc.
  
  Author: GitHub Copilot for Azure
  Version: 1.0.0
  Last Updated: 2025-10-30
*/

// ============================================================================
// PARAMETERS
// ============================================================================

@description('The name of the storage account. Must be globally unique, 3-24 characters, lowercase letters and numbers only.')
@minLength(3)
@maxLength(24)
param storageAccountName string

@description('Environment for deployment. Affects SKU selection and retention policies.')
@allowed(['dev', 'test', 'prod'])
param environment string = 'dev'

@description('Azure region for deployment.')
param location string = resourceGroup().location

@description('Storage account SKU. Determines redundancy and performance characteristics.')
@allowed(['Standard_LRS', 'Standard_GRS', 'Standard_RAGRS', 'Standard_ZRS', 'Standard_GZRS', 'Standard_RAGZRS'])
param skuName string = environment == 'prod' ? 'Standard_GZRS' : 'Standard_LRS'

@description('Storage account kind. StorageV2 is recommended for general-purpose accounts.')
@allowed(['Storage', 'StorageV2', 'BlobStorage', 'FileStorage', 'BlockBlobStorage'])
param kind string = 'StorageV2'

@description('Access tier for blob storage. Hot for frequently accessed data, Cool for infrequently accessed.')
@allowed(['Hot', 'Cool', 'Premium'])
param accessTier string = 'Hot'

@description('Blob container names to create.')
param containerNames array = ['uploads', 'processed', 'archive']

@description('Enable blob versioning for data protection.')
param enableBlobVersioning bool = true

@description('Enable blob change feed for tracking changes.')
param enableChangeFeed bool = environment != 'dev'

@description('Enable point-in-time restore for blobs (requires versioning and change feed).')
param enableBlobRestore bool = environment == 'prod'

@description('Number of days to retain deleted blobs (soft delete).')
@minValue(1)
@maxValue(365)
param blobSoftDeleteRetentionDays int = environment == 'prod' ? 14 : 7

@description('Number of days to retain deleted containers (soft delete).')
@minValue(1)
@maxValue(365)
param containerSoftDeleteRetentionDays int = environment == 'prod' ? 14 : 7

@description('Lifecycle management rule: Move blobs to Cool tier after this many days.')
@minValue(0)
@maxValue(36500)
param daysToMoveToCool int = 30

@description('Lifecycle management rule: Move blobs to Archive tier after this many days.')
@minValue(0)
@maxValue(36500)
param daysToMoveToArchive int = 90

@description('Lifecycle management rule: Delete blobs after this many days.')
@minValue(1)
@maxValue(36500)
param daysToDeleteBlob int = 365

@description('Log Analytics workspace resource ID for diagnostics. If not provided, diagnostics will not be configured.')
param logAnalyticsWorkspaceId string = ''

@description('Minimum TLS version for secure connections.')
@allowed(['TLS1_0', 'TLS1_1', 'TLS1_2', 'TLS1_3'])
param minimumTlsVersion string = 'TLS1_2'

@description('Enable public network access. Set to false for private endpoint-only access.')
param allowPublicNetworkAccess bool = true

@description('Allow blob public access (anonymous access to containers/blobs). Should be false for security.')
param allowBlobPublicAccess bool = false

@description('Allow cross-tenant replication. Should be false unless explicitly needed.')
param allowCrossTenantReplication bool = false

@description('Enable hierarchical namespace (Data Lake Storage Gen2).')
param enableHierarchicalNamespace bool = false

@description('Resource tags for organization and cost tracking.')
param tags object = {
  Environment: environment
  ManagedBy: 'Bicep'
  Purpose: 'Demo Storage Account'
  CreatedDate: utcNow('yyyy-MM-dd')
}

// ============================================================================
// VARIABLES
// ============================================================================

var blobRestoreRetentionDays = 6 // Must be less than soft delete retention
var publicNetworkAccessValue = allowPublicNetworkAccess ? 'Enabled' : 'Disabled'

// ============================================================================
// RESOURCES
// ============================================================================

// Storage Account
resource storageAccount 'Microsoft.Storage/storageAccounts@2025-01-01' = {
  name: storageAccountName
  location: location
  sku: {
    name: skuName
  }
  kind: kind
  tags: tags
  
  identity: {
    type: 'SystemAssigned'
  }
  
  properties: {
    // Access Configuration
    accessTier: accessTier
    publicNetworkAccess: publicNetworkAccessValue
    allowBlobPublicAccess: allowBlobPublicAccess
    allowCrossTenantReplication: allowCrossTenantReplication
    allowSharedKeyAccess: true // Set to false if using Entra ID only
    defaultToOAuthAuthentication: false
    
    // Security Settings
    supportsHttpsTrafficOnly: true
    minimumTlsVersion: minimumTlsVersion
    
    // Advanced Features
    isHnsEnabled: enableHierarchicalNamespace
    isNfsV3Enabled: false
    isSftpEnabled: false
    isLocalUserEnabled: false
    
    // Encryption (default Microsoft-managed keys)
    encryption: {
      keySource: 'Microsoft.Storage'
      requireInfrastructureEncryption: environment == 'prod'
      services: {
        blob: {
          enabled: true
          keyType: 'Account'
        }
        file: {
          enabled: true
          keyType: 'Account'
        }
        queue: {
          enabled: true
          keyType: 'Service'
        }
        table: {
          enabled: true
          keyType: 'Service'
        }
      }
    }
    
    // Network Access Control
    networkAcls: {
      defaultAction: 'Allow' // Change to 'Deny' with VNet rules for production
      bypass: 'AzureServices'
      ipRules: []
      virtualNetworkRules: []
    }
    
    // SAS Policy (recommended for security)
    sasPolicy: {
      sasExpirationPeriod: '01.00:00:00' // 1 day
      expirationAction: 'Log'
    }
  }
}

// Blob Service Configuration
resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2025-01-01' = {
  parent: storageAccount
  name: 'default'
  properties: {
    // Soft Delete for Blobs
    deleteRetentionPolicy: {
      enabled: true
      days: blobSoftDeleteRetentionDays
      allowPermanentDelete: false
    }
    
    // Soft Delete for Containers
    containerDeleteRetentionPolicy: {
      enabled: true
      days: containerSoftDeleteRetentionDays
    }
    
    // Blob Versioning
    isVersioningEnabled: enableBlobVersioning
    
    // Change Feed (required for point-in-time restore)
    changeFeed: {
      enabled: enableChangeFeed
      retentionInDays: enableChangeFeed ? 7 : null
    }
    
    // Point-in-Time Restore
    restorePolicy: enableBlobRestore ? {
      enabled: true
      days: blobRestoreRetentionDays
    } : null
    
    // Last Access Time Tracking (for lifecycle management)
    lastAccessTimeTrackingPolicy: {
      enable: true
      name: 'AccessTimeTracking'
      trackingGranularityInDays: 1
      blobType: ['blockBlob']
    }
  }
}

// Blob Containers
resource containers 'Microsoft.Storage/storageAccounts/blobServices/containers@2025-01-01' = [for containerName in containerNames: {
  parent: blobService
  name: containerName
  properties: {
    publicAccess: 'None' // Never allow public access
    metadata: {
      environment: environment
      purpose: 'Application data storage'
      createdBy: 'Bicep template'
    }
  }
}]

// Lifecycle Management Policy
resource lifecyclePolicy 'Microsoft.Storage/storageAccounts/managementPolicies@2025-01-01' = {
  parent: storageAccount
  name: 'default'
  properties: {
    policy: {
      rules: [
        {
          name: 'tierToCool'
          enabled: true
          type: 'Lifecycle'
          definition: {
            filters: {
              blobTypes: ['blockBlob']
              prefixMatch: []
            }
            actions: {
              baseBlob: {
                tierToCool: {
                  daysAfterModificationGreaterThan: daysToMoveToCool
                }
              }
              snapshot: {
                tierToCool: {
                  daysAfterCreationGreaterThan: daysToMoveToCool
                }
              }
              version: enableBlobVersioning ? {
                tierToCool: {
                  daysAfterCreationGreaterThan: daysToMoveToCool
                }
              } : null
            }
          }
        }
        {
          name: 'tierToArchive'
          enabled: true
          type: 'Lifecycle'
          definition: {
            filters: {
              blobTypes: ['blockBlob']
              prefixMatch: ['archive/']
            }
            actions: {
              baseBlob: {
                tierToArchive: {
                  daysAfterModificationGreaterThan: daysToMoveToArchive
                }
              }
              snapshot: {
                tierToArchive: {
                  daysAfterCreationGreaterThan: daysToMoveToArchive
                }
              }
              version: enableBlobVersioning ? {
                tierToArchive: {
                  daysAfterCreationGreaterThan: daysToMoveToArchive
                }
              } : null
            }
          }
        }
        {
          name: 'deleteOldBlobs'
          enabled: true
          type: 'Lifecycle'
          definition: {
            filters: {
              blobTypes: ['blockBlob']
              prefixMatch: []
            }
            actions: {
              baseBlob: {
                delete: {
                  daysAfterModificationGreaterThan: daysToDeleteBlob
                }
              }
              snapshot: {
                delete: {
                  daysAfterCreationGreaterThan: daysToDeleteBlob
                }
              }
              version: enableBlobVersioning ? {
                delete: {
                  daysAfterCreationGreaterThan: daysToDeleteBlob
                }
              } : null
            }
          }
        }
        {
          name: 'deleteOldSnapshots'
          enabled: true
          type: 'Lifecycle'
          definition: {
            filters: {
              blobTypes: ['blockBlob']
            }
            actions: {
              snapshot: {
                delete: {
                  daysAfterCreationGreaterThan: 30
                }
              }
            }
          }
        }
      ]
    }
  }
}

// Diagnostic Settings (optional - only if Log Analytics workspace provided)
resource diagnosticSettings 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (!empty(logAnalyticsWorkspaceId)) {
  scope: storageAccount
  name: '${storageAccountName}-diagnostics'
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      {
        categoryGroup: 'allLogs'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: environment == 'prod' ? 90 : 30
        }
      }
      {
        categoryGroup: 'audit'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: environment == 'prod' ? 90 : 30
        }
      }
    ]
    metrics: [
      {
        category: 'Transaction'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: environment == 'prod' ? 90 : 30
        }
      }
      {
        category: 'Capacity'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: environment == 'prod' ? 90 : 30
        }
      }
    ]
  }
}

// Blob Service Diagnostic Settings
resource blobDiagnosticSettings 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (!empty(logAnalyticsWorkspaceId)) {
  scope: blobService
  name: '${storageAccountName}-blob-diagnostics'
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      {
        category: 'StorageRead'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: 30
        }
      }
      {
        category: 'StorageWrite'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: 30
        }
      }
      {
        category: 'StorageDelete'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: 30
        }
      }
    ]
    metrics: [
      {
        category: 'Transaction'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: 30
        }
      }
    ]
  }
}

// ============================================================================
// OUTPUTS
// ============================================================================

@description('Storage account resource ID.')
output storageAccountId string = storageAccount.id

@description('Storage account name.')
output storageAccountName string = storageAccount.name

@description('Primary blob endpoint URL.')
output blobEndpoint string = storageAccount.properties.primaryEndpoints.blob

@description('Primary endpoints for all storage services.')
output primaryEndpoints object = storageAccount.properties.primaryEndpoints

@description('System-assigned managed identity principal ID.')
output principalId string = storageAccount.identity.principalId

@description('Container names created.')
output containerNames array = [for (name, i) in containerNames: containers[i].name]

@description('Container endpoints.')
output containerEndpoints array = [for containerName in containerNames: {
  name: containerName
  endpoint: '${storageAccount.properties.primaryEndpoints.blob}${containerName}/'
}]

@description('Storage account connection string reference (use with caution - prefer managed identities).')
output connectionStringReference string = 'Use managed identity or retrieve via: az storage account show-connection-string --name ${storageAccountName} --resource-group ${resourceGroup().name}'

@description('Environment deployed to.')
output environment string = environment

@description('Lifecycle management policy status.')
output lifecyclePolicyEnabled bool = true

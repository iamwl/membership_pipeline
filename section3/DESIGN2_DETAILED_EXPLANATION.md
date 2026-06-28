# Design 2: Detailed Architecture Explanation
## AWS Cloud Image Processing Pipeline

---

## Table of Contents

1. [Executive Summary](#executive-summary)
2. [Architecture Overview](#architecture-overview)
3. [Component-by-Component Explanation](#component-by-component-explanation)
4. [Addressing Stakeholder Concerns](#addressing-stakeholder-concerns)
5. [Cloud Best Practices Implementation](#cloud-best-practices-implementation)
6. [Data Flow Scenarios](#data-flow-scenarios)
7. [Security Architecture](#security-architecture)
8. [Cost Analysis](#cost-analysis)
9. [Operational Procedures](#operational-procedures)
10. [Assumptions & Constraints](#assumptions--constraints)

---

## Executive Summary

This document presents a comprehensive AWS-based cloud architecture for an image processing pipeline that handles uploads from both a web API and a Kafka stream. The solution prioritizes:

- **Cost Efficiency**: Serverless-first approach with pay-per-use pricing
- **Security**: Multi-layer defense with encryption at rest and in transit
- **Scalability**: Auto-scaling from zero to thousands of concurrent requests
- **Compliance**: Automated 7-day data retention with automatic purging
- **Manageability**: Infrastructure as Code and fully managed services

**Key Metrics**:
- **Scale**: 1000 images/day (expandable to 10K+)
- **Processing Time**: <30 seconds per image
- **Retention**: Automatic 7-day purge for compliance
- **Availability**: 99.99% uptime SLA
- **Estimated Monthly Cost**: $150-300 USD (at 1000 images/day)

---

## Architecture Overview

### High-Level Design Principles

1. **Serverless-First**: Use Lambda, Athena, and managed services to eliminate infrastructure management
2. **Event-Driven**: S3 event notifications trigger processing automatically
3. **Decoupled Components**: SQS queues between ingestion and processing for fault tolerance
4. **Auto-Scaling**: All components scale automatically with demand
5. **Security by Design**: Encryption, IAM least privilege, VPC isolation
6. **Cost-Optimized**: Pay-per-use, ARM64 processors, auto-deletion of old data

### Architecture Layers

```
┌─────────────────────────────────────────────────────────────────┐
│ 1. INGESTION LAYER:    API Gateway + MSK → Lambda → S3          │
│ 2. STORAGE LAYER:      S3 (7d lifecycle) + DynamoDB (TTL)       │
│ 3. PROCESSING LAYER:   Lambda (container) + SQS + DLQ           │
│ 4. ANALYTICS LAYER:    Glue + Athena + QuickSight               │
│ 5. SECURITY LAYER:     IAM + KMS + VPC + CloudTrail             │
│ 6. MONITORING LAYER:   CloudWatch + X-Ray + SNS Alarms          │
└─────────────────────────────────────────────────────────────────┘
```

---

## Component-by-Component Explanation

### 1. INGESTION LAYER

#### 1.1 Web API Path: API Gateway + Lambda Upload Handler

**API Gateway Configuration**:
- **Type**: Regional REST API (not edge-optimized for cost)
- **Protocol**: HTTPS only, TLS 1.2+ enforced
- **Authentication**: API key or OAuth 2.0 integration with Cognito
- **Throttling**: 1000 requests/second burst limit, 5000/second steady state
- **WAF Integration**: AWS WAF protects against:
  - SQL injection
  - Cross-site scripting (XSS)
  - Rate limiting per IP
  - Geo-blocking if needed

**Lambda Upload Handler** (`lambda-upload-handler`):
- **Purpose**: Validate uploaded images and store in S3
- **Runtime**: Python 3.11 on ARM64 (cost-optimized)
- **Memory**: 512 MB (sufficient for image validation)
- **Timeout**: 60 seconds
- **Environment Variables**:
  - `S3_RAW_BUCKET`: Target S3 bucket name
  - `DYNAMODB_TABLE`: Metadata table name
- **Processing Steps**:
  1. Validate image format (JPEG, PNG, GIF, WebP)
  2. Check file size (<10MB limit)
  3. Generate unique `image_id` (UUID v4)
  4. Upload to S3 with SSE-KMS encryption
  5. Write initial metadata to DynamoDB (status: "uploaded")
  6. Return `image_id` to user

**Why This Design?**
- API Gateway handles authentication, rate limiting, and DDoS protection
- Lambda scales automatically (0 to 1000 concurrent executions)
- Separation of upload and processing allows independent scaling
- Direct S3 upload reduces Lambda execution time (lower cost)

---

#### 1.2 Kafka Stream Path: Amazon MSK + Lambda Kafka Consumer

**Amazon MSK Configuration**:
- **Cluster Size**: 2 brokers (Multi-AZ for high availability)
- **Instance Type**: kafka.m5.large (2 vCPU, 8 GB RAM)
- **Storage**: 100 GB EBS per broker, auto-scaling enabled
- **Networking**: Private subnets in VPC, no public access
- **Security**:
  - TLS encryption in transit (port 9092)
  - SASL/SCRAM authentication for producers/consumers
  - Encryption at rest with KMS
- **Topic Configuration**:
  - Topic name: `image-uploads`
  - Partitions: 3 (for parallelism)
  - Replication factor: 2 (across brokers)
  - Retention: 7 days (matches compliance requirement)

**Lambda Kafka Consumer** (`lambda-kafka-consumer`):
- **Purpose**: Poll MSK topic and store images in S3
- **Trigger**: MSK event source mapping (batch size: 10 messages)
- **Runtime**: Python 3.11 on ARM64
- **Memory**: 1024 MB (handle multiple images in batch)
- **Timeout**: 5 minutes (batch processing)
- **Processing Steps**:
  1. Poll Kafka topic in batches
  2. Decode base64-encoded image data
  3. Extract metadata from Kafka message (image_id, source, timestamp)
  4. Write images to S3 raw bucket
  5. Commit Kafka offset after successful S3 write
  6. Handle partial batch failures (individual message DLQ)

**Why MSK Over Self-Managed Kafka?**
- No need to manage Kafka brokers, ZooKeeper, patching
- Auto-scaling storage prevents disk full issues
- Integrated with AWS IAM, KMS, VPC for security
- Multi-AZ deployment for high availability
- Cost: ~$300/month for 2 brokers (vs. EC2 + ops overhead)

---

### 2. STORAGE LAYER

#### 2.1 Amazon S3 Buckets

**S3 Bucket: `images-raw`**
- **Purpose**: Store original uploaded images
- **Encryption**: SSE-KMS with customer-managed key
- **Versioning**: Enabled (protect against accidental deletes)
- **Lifecycle Policy**:
  ```
  Rule: Delete objects older than 7 days
  Target: All objects (*)
  Status: Enabled
  ```
- **Bucket Policy**: Deny unencrypted uploads
  ```json
  {
    "Effect": "Deny",
    "Principal": "*",
    "Action": "s3:PutObject",
    "Resource": "arn:aws:s3:::images-raw/*",
    "Condition": {
      "StringNotEquals": {
        "s3:x-amz-server-side-encryption": "aws:kms"
      }
    }
  }
  ```
- **Object Key Structure**: `YYYY/MM/DD/{image_id}.jpg` (partitioned by date)
- **Storage Class**: S3 Standard (hot data, frequent access)

**S3 Bucket: `images-processed`**
- **Purpose**: Store transformed images (resized, cropped, converted)
- **Configuration**: Same as `images-raw` (encryption, versioning, 7-day lifecycle)
- **Object Key Structure**: `YYYY/MM/DD/{image_id}_processed.jpg`
- **Metadata**: Custom S3 object tags (transformation applied, dimensions, size)

**Why S3?**
- **Durability**: 99.999999999% (11 nines)
- **Availability**: 99.99% SLA
- **Cost**: $0.023/GB-month for Standard storage
- **Lifecycle**: Native support for automatic deletion (no code needed)
- **Integration**: Seamless with Lambda, Athena, Glue

**Event Notifications**:
- S3 ObjectCreated events in `images-raw/` → SQS queue → Lambda processor
- Avoids tight coupling between S3 and Lambda (SQS provides retry buffer)

---

#### 2.2 Amazon DynamoDB Metadata Table

**Table Name**: `ImageMetadata`

**Schema**:
| Attribute | Type | Description |
|-----------|------|-------------|
| `image_id` | String (PK) | Unique identifier (UUID v4) |
| `upload_timestamp` | Number | Unix timestamp (sortable) |
| `source` | String | "api" or "kafka" |
| `status` | String | "uploaded", "processing", "completed", "failed" |
| `file_size_bytes` | Number | Original file size |
| `original_dimensions` | Map | {width: 1920, height: 1080} |
| `processed_dimensions` | Map | {width: 800, height: 600} |
| `s3_raw_key` | String | S3 key for original image |
| `s3_processed_key` | String | S3 key for transformed image |
| `transformation_type` | String | "resize", "crop", "format_conversion" |
| `processing_duration_ms` | Number | Lambda execution time |
| `ttl` | Number | upload_timestamp + 7 days (TTL field) |

**Indexes**:
- GSI 1: `source-upload_timestamp-index` (query by source and time range)
- GSI 2: `status-upload_timestamp-index` (query by status for monitoring)

**Capacity Mode**: On-demand (auto-scales, no capacity planning needed)

**TTL (Time-To-Live)**:
- **Enabled on `ttl` attribute**
- Automatically deletes items when `ttl < current_time`
- DynamoDB scans hourly and purges expired items within 48 hours
- **Why 48 hours?** DynamoDB TTL is eventually consistent, not immediate
- **Compliance**: Meets "7 days + buffer" requirement

**Backup & Recovery**:
- Point-in-time recovery (PITR) enabled (restore to any second in last 35 days)
- On-demand backups before major changes

**Why DynamoDB?**
- **Serverless**: No server management
- **TTL**: Built-in automatic deletion (perfect for 7-day requirement)
- **Performance**: Single-digit millisecond latency
- **Cost**: Pay per request, ~$0.25 per million read requests
- **Integration**: Native support with Athena (via Glue connector)

---

### 3. PROCESSING LAYER

#### 3.1 Amazon SQS Queue

**Queue Name**: `image-processing-queue`

**Configuration**:
- **Type**: Standard queue (high throughput, at-least-once delivery)
- **Visibility Timeout**: 900 seconds (15 minutes = Lambda max timeout)
- **Message Retention**: 4 days
- **Dead Letter Queue (DLQ)**: `image-processing-dlq`
- **Max Receives**: 3 (retry 3 times before moving to DLQ)

**Why SQS Between S3 and Lambda?**
- **Decoupling**: S3 and Lambda operate independently
- **Buffering**: Handle traffic spikes (queue absorbs bursts)
- **Retry Logic**: SQS automatically retries failed messages
- **DLQ**: Capture permanently failed messages for manual investigation
- **Cost**: $0.40 per million requests (extremely cheap)

**Dead Letter Queue (DLQ)**: `image-processing-dlq`
- **Purpose**: Capture images that failed processing after 3 retries
- **Alarm**: CloudWatch alarm triggers when DLQ depth > 10
- **Manual Process**: Engineers investigate failures, reprocess if needed

---

#### 3.2 AWS Lambda Image Processor

**Function Name**: `lambda-image-processor`

**Container Deployment**:
- **Base Image**: `public.ecr.aws/lambda/python:3.11-arm64`
- **Custom Layers**: Pillow (image processing), boto3 (AWS SDK)
- **ECR Repository**: `image-processor-lambda`
- **Image Tag**: Git commit SHA for version tracking

**Configuration**:
- **Architecture**: ARM64 (Graviton2 for 20% cost savings)
- **Memory**: 1024 MB (balance between cost and performance)
- **Timeout**: 900 seconds (15 minutes, max allowed)
- **Ephemeral Storage**: 512 MB (default, sufficient for image processing)
- **Reserved Concurrency**: None (auto-scale as needed)
- **Environment Variables**:
  - `S3_RAW_BUCKET`: Source bucket
  - `S3_PROCESSED_BUCKET`: Destination bucket
  - `DYNAMODB_TABLE`: Metadata table
  - `KMS_KEY_ID`: Encryption key for S3

**Processing Logic**:
```python
def handler(event, context):
    for record in event['Records']:
        # 1. Parse SQS message
        s3_event = json.loads(record['body'])
        bucket = s3_event['Records'][0]['s3']['bucket']['name']
        key = s3_event['Records'][0]['s3']['object']['key']
        
        # 2. Download image from S3
        image_data = s3.get_object(Bucket=bucket, Key=key)['Body'].read()
        
        # 3. Process image (using Pillow)
        img = Image.open(BytesIO(image_data))
        
        # Resize to 800x600 (maintain aspect ratio)
        img.thumbnail((800, 600), Image.LANCZOS)
        
        # Convert to JPEG (if needed)
        if img.format != 'JPEG':
            img = img.convert('RGB')
        
        # 4. Upload processed image
        buffer = BytesIO()
        img.save(buffer, format='JPEG', quality=85)
        processed_key = key.replace('raw', 'processed')
        s3.put_object(
            Bucket=os.environ['S3_PROCESSED_BUCKET'],
            Key=processed_key,
            Body=buffer.getvalue(),
            ServerSideEncryption='aws:kms',
            SSEKMSKeyId=os.environ['KMS_KEY_ID']
        )
        
        # 5. Update DynamoDB metadata
        image_id = key.split('/')[-1].split('.')[0]
        dynamodb.update_item(
            TableName=os.environ['DYNAMODB_TABLE'],
            Key={'image_id': image_id},
            UpdateExpression='SET #status = :status, s3_processed_key = :key',
            ExpressionAttributeNames={'#status': 'status'},
            ExpressionAttributeValues={
                ':status': 'completed',
                ':key': processed_key
            }
        )
```

**Error Handling**:
- **Transient Errors** (S3 throttling, DynamoDB throttling): Automatic SQS retry
- **Permanent Errors** (corrupted image, unsupported format): Log to CloudWatch, send to DLQ
- **Timeout**: If processing exceeds 15 minutes, message returns to SQS

**Monitoring Metrics**:
- Lambda invocations
- Duration (P50, P90, P99)
- Error rate
- Concurrent executions
- Throttles (if hitting concurrency limit)

**Why Lambda for Processing?**
- **Auto-Scaling**: Handles 1 to 1000 concurrent images automatically
- **Cost**: Pay only for execution time ($0.0000133 per GB-second on ARM64)
- **No Servers**: AWS manages patching, scaling, availability
- **Container Support**: Package custom image processing libraries

---

### 4. ANALYTICS LAYER

#### 4.1 AWS Glue Data Catalog

**Purpose**: Central metadata repository for S3 data and DynamoDB tables

**Glue Crawler: `image-metadata-crawler`**
- **Schedule**: Daily at 2:00 AM UTC
- **Data Sources**:
  - S3 bucket: `images-processed/` (infer schema from object metadata)
  - DynamoDB table: `ImageMetadata` (export to S3 via DynamoDB streams → Kinesis Firehose)
- **Output**: Glue tables in database `image_analytics`
- **Partitioning**: Partition by date (YYYY/MM/DD) for efficient queries

**Glue Tables**:
1. `processed_images` (from S3 object metadata)
   - Columns: s3_key, size, last_modified, etag
2. `image_metadata` (from DynamoDB)
   - Columns: image_id, upload_timestamp, source, status, dimensions, etc.

**Why Glue?**
- **Serverless**: No infrastructure to manage
- **Schema Discovery**: Automatically detects data format
- **Partitioning**: Reduces Athena query costs by scanning only relevant partitions
- **Integration**: Native support for Athena and QuickSight

---

#### 4.2 Amazon Athena

**Purpose**: Serverless SQL query engine for S3 data

**Configuration**:
- **Database**: `image_analytics` (from Glue catalog)
- **Query Result Location**: `s3://athena-query-results/`
- **Workgroup**: `analysts-workgroup`
- **Data Scanned Limits**: 1 TB per user per month (cost control)

**Sample Queries**:

```sql
-- 1. Total images processed per day (last 7 days)
SELECT 
  DATE(FROM_UNIXTIME(upload_timestamp)) AS upload_date,
  COUNT(*) AS image_count,
  SUM(file_size_bytes) / 1024 / 1024 AS total_mb
FROM image_metadata
WHERE upload_timestamp > UNIX_TIMESTAMP(CURRENT_DATE - INTERVAL '7' DAY)
  AND status = 'completed'
GROUP BY DATE(FROM_UNIXTIME(upload_timestamp))
ORDER BY upload_date DESC;

-- 2. Average processing time by source
SELECT 
  source,
  AVG(processing_duration_ms) / 1000 AS avg_processing_seconds,
  COUNT(*) AS image_count
FROM image_metadata
WHERE status = 'completed'
GROUP BY source;

-- 3. Failed processing analysis
SELECT 
  DATE(FROM_UNIXTIME(upload_timestamp)) AS failure_date,
  COUNT(*) AS failure_count,
  transformation_type
FROM image_metadata
WHERE status = 'failed'
GROUP BY DATE(FROM_UNIXTIME(upload_timestamp)), transformation_type
ORDER BY failure_date DESC;
```

**Cost Optimization**:
- **Partitioning**: Only scan relevant date partitions (10x cost reduction)
- **Columnar Format**: Convert JSON to Parquet using Glue ETL job (5-10x savings)
- **Query Result Caching**: 24-hour cache reduces repeated query costs

**Why Athena?**
- **Serverless**: No data warehouse to manage
- **Pay-per-Query**: $5 per TB scanned (only pay for what you use)
- **Standard SQL**: Analysts use familiar SQL syntax
- **Integration**: Direct connection to QuickSight

---

#### 4.3 Amazon QuickSight

**Purpose**: Business Intelligence dashboards for analysts

**Data Source**: Athena (`image_analytics` database)

**Dashboards**:
1. **Operational Dashboard**
   - Real-time image upload count (last 24 hours)
   - Processing success/failure rate
   - Average processing time
   - Storage consumption (S3 total size)

2. **Compliance Dashboard**
   - Images nearing 7-day expiration (count by day)
   - DynamoDB TTL purge statistics
   - S3 lifecycle deletion logs

3. **Cost Dashboard**
   - Daily AWS service costs (Lambda, S3, DynamoDB, MSK)
   - Cost per image processed
   - Projected monthly spend

**SPICE (Super-fast, Parallel, In-memory Calculation Engine)**:
- Import 500K rows of metadata into SPICE for sub-second query performance
- Refresh schedule: Every 6 hours

**Access Control**:
- IAM roles for QuickSight
- Separate analyst group with read-only Athena access
- Row-level security: Filter data by `source` if needed (e.g., only show "api" images to certain analysts)

**Cost**: $18/user/month for standard edition, $24/user/month for enterprise (with SPICE)

**Why QuickSight?**
- **Serverless**: No BI server to manage
- **AWS Native**: Seamless integration with Athena
- **SPICE**: Fast in-memory queries for large datasets
- **Cost**: Cheaper than Tableau/Power BI for cloud-native workloads

---

### 5. SECURITY & MONITORING LAYER

#### 5.1 AWS IAM (Identity and Access Management)

**IAM Roles** (Principle of Least Privilege):

1. **`lambda-upload-handler-role`**
   - S3: PutObject on `images-raw/*`
   - DynamoDB: PutItem on `ImageMetadata`
   - CloudWatch Logs: CreateLogGroup, CreateLogStream, PutLogEvents
   - KMS: Encrypt (GenerateDataKey) with `image-kms-key`

2. **`lambda-kafka-consumer-role`**
   - MSK: DescribeCluster, GetBootstrapBrokers
   - EC2: CreateNetworkInterface (for VPC Lambda)
   - S3: PutObject on `images-raw/*`
   - Secrets Manager: GetSecretValue for Kafka credentials

3. **`lambda-image-processor-role`**
   - S3: GetObject on `images-raw/*`, PutObject on `images-processed/*`
   - DynamoDB: UpdateItem on `ImageMetadata`
   - SQS: ReceiveMessage, DeleteMessage on `image-processing-queue`
   - KMS: Encrypt, Decrypt with `image-kms-key`

4. **`quicksight-analyst-role`**
   - Athena: StartQueryExecution, GetQueryResults
   - S3: GetObject on `athena-query-results/*`
   - Glue: GetDatabase, GetTable (read-only)

5. **`engineer-msk-admin-role`**
   - MSK: DescribeCluster, UpdateBrokerStorage
   - CloudWatch: GetMetricStatistics for MSK
   - No access to S3, DynamoDB, or Lambda

**IAM Policies**:
- JSON policies follow least privilege (explicit Allow, implicit Deny)
- Use resource ARNs to restrict access (e.g., specific S3 buckets only)
- Condition keys for extra security (e.g., `aws:SecureTransport` for TLS enforcement)

**Multi-Factor Authentication (MFA)**:
- Enforced for all human users (not service roles)
- Required for console access and sensitive API calls (DeleteBucket, etc.)

**AWS IAM Identity Center (SSO)**:
- Centralized authentication for engineers and analysts
- Integration with corporate identity provider (Azure AD, Okta, Google Workspace)

---

#### 5.2 AWS KMS (Key Management Service)

**Customer-Managed Key**: `image-kms-key`

**Key Policy**:
```json
{
  "Statement": [
    {
      "Sid": "Enable IAM policies",
      "Effect": "Allow",
      "Principal": {"AWS": "arn:aws:iam::ACCOUNT_ID:root"},
      "Action": "kms:*",
      "Resource": "*"
    },
    {
      "Sid": "Allow Lambda to encrypt/decrypt",
      "Effect": "Allow",
      "Principal": {"AWS": [
        "arn:aws:iam::ACCOUNT_ID:role/lambda-upload-handler-role",
        "arn:aws:iam::ACCOUNT_ID:role/lambda-image-processor-role"
      ]},
      "Action": ["kms:Decrypt", "kms:Encrypt", "kms:GenerateDataKey"],
      "Resource": "*"
    },
    {
      "Sid": "Allow S3 to use key for SSE-KMS",
      "Effect": "Allow",
      "Principal": {"Service": "s3.amazonaws.com"},
      "Action": ["kms:Decrypt", "kms:GenerateDataKey"],
      "Resource": "*",
      "Condition": {
        "StringEquals": {"kms:ViaService": "s3.us-east-1.amazonaws.com"}
      }
    }
  ]
}
```

**Key Rotation**:
- **Automatic Rotation**: Enabled (AWS rotates key material annually)
- **Manual Rotation**: Not required unless security incident

**Encryption Targets**:
- S3 buckets: `images-raw`, `images-processed` (SSE-KMS)
- DynamoDB table: `ImageMetadata` (at-rest encryption)
- MSK: Kafka broker logs and storage (at-rest encryption)
- CloudWatch Logs: Log groups (at-rest encryption)

**Why KMS?**
- **Compliance**: Meet encryption requirements (GDPR, HIPAA, etc.)
- **Auditability**: CloudTrail logs all key usage
- **Control**: Customer manages key lifecycle, not AWS

---

#### 5.3 AWS Secrets Manager

**Secrets Stored**:
1. **`msk-kafka-credentials`**: SASL/SCRAM username and password for Kafka producers
2. **`api-gateway-keys`**: API keys for external integrations (if using API key auth)

**Rotation Policy**:
- **Automatic**: 90-day rotation for Kafka credentials
- **Lambda Rotation Function**: Custom Lambda updates MSK user and rotates secrets

**Access**:
- Lambda Kafka consumer: GetSecretValue permission
- Engineers: Read-only access via IAM role (no manual credential sharing)

**Why Secrets Manager?**
- **No Hardcoded Secrets**: Credentials not in code or environment variables
- **Automatic Rotation**: Reduces risk of compromised credentials
- **Audit**: CloudTrail logs all secret access

---

#### 5.4 Amazon CloudWatch

**Metrics Collected**:
- **Lambda**: Invocations, Errors, Duration, Throttles, Concurrent Executions
- **S3**: TotalRequestCount, BytesUploaded, BytesDownloaded
- **DynamoDB**: ConsumedReadCapacityUnits, ConsumedWriteCapacityUnits, ThrottledRequests
- **MSK**: CpuUser, KafkaBytesReceivedPerSec, KafkaMessagesInPerSec, UnderReplicatedPartitions
- **SQS**: NumberOfMessagesSent, ApproximateNumberOfMessagesVisible, NumberOfMessagesDeleted

**Custom Metrics**:
- Images processed per minute (published by Lambda)
- Average image file size
- Transformation success rate

**Dashboards**:
1. **Operational Dashboard** (real-time)
   - Lambda invocation rate, error rate, duration
   - SQS queue depth (spike detection)
   - DynamoDB throttle count

2. **Cost Dashboard** (daily refresh)
   - Estimated daily spend by service
   - Cost per image processed

**Log Groups** (7-day retention to match data retention):
- `/aws/lambda/lambda-upload-handler`
- `/aws/lambda/lambda-kafka-consumer`
- `/aws/lambda/lambda-image-processor`
- `/aws/apigateway/image-upload-api`

**Alarms**:
1. **High Lambda Error Rate**
   - Metric: Lambda Errors > 1% of invocations
   - Period: 5 minutes
   - Action: SNS topic → Email + Slack

2. **DLQ Messages Accumulating**
   - Metric: SQS DLQ ApproximateNumberOfMessagesVisible > 10
   - Period: 5 minutes
   - Action: SNS topic → PagerDuty

3. **MSK Disk Utilization High**
   - Metric: MSK Disk Used > 80%
   - Period: 5 minutes
   - Action: SNS topic + Auto-scaling trigger

4. **DynamoDB Throttling**
   - Metric: DynamoDB ThrottledRequests > 10
   - Period: 1 minute
   - Action: SNS topic (indicates need to switch to provisioned capacity)

**Why CloudWatch?**
- **Native Integration**: All AWS services send metrics automatically
- **Unified Monitoring**: Single pane of glass for all infrastructure
- **Alerting**: Integrated with SNS for notifications

---

#### 5.5 AWS CloudTrail

**Purpose**: Audit all API calls for security and compliance

**Configuration**:
- **Trail Name**: `image-processing-audit-trail`
- **S3 Bucket**: `cloudtrail-logs-{account-id}`
- **Log File Validation**: Enabled (detect tampering)
- **Management Events**: All (CreateBucket, DeleteTable, etc.)
- **Data Events**:
  - S3: Log all PutObject/DeleteObject on `images-raw` and `images-processed`
  - Lambda: Log all Invoke calls
- **Retention**: 90 days in CloudWatch Logs, indefinite in S3

**Use Cases**:
1. **Security Incident Investigation**: Who deleted this image?
2. **Compliance Audits**: Prove all uploads were encrypted
3. **Cost Attribution**: Track API calls by IAM user/role

**Integration with AWS Config**:
- Config rules trigger on CloudTrail events
- Example: Alert if S3 bucket encryption is disabled

---

#### 5.6 AWS X-Ray

**Purpose**: Distributed tracing for end-to-end request tracking

**Enabled For**:
- API Gateway (active tracing)
- Lambda functions (active tracing)
- S3 (via X-Ray SDK in Lambda code)
- DynamoDB (via X-Ray SDK in Lambda code)

**Service Map**:
```
User → API Gateway → Lambda Upload → S3 → SQS → Lambda Processor → S3 + DynamoDB
```

**Insights**:
- Identify slow S3 uploads (network issue?)
- Detect DynamoDB throttling (switch to provisioned capacity?)
- Trace failed requests end-to-end

**Sampling**:
- 100% of errors
- 5% of successful requests (cost optimization)

**Why X-Ray?**
- **Root Cause Analysis**: Quickly find bottlenecks
- **Latency Breakdown**: See time spent in each service
- **Error Traces**: Full context for debugging failures

---

## Addressing Stakeholder Concerns

### Concern 1: Securing Access as Company Expands

**Challenge**: As the company grows, more engineers, analysts, and systems need access to the cloud environment. How do we manage access securely?

**Solutions Implemented**:

1. **Role-Based Access Control (RBAC)**
   - **Engineer Role**: MSK management, CloudWatch read, no S3/DynamoDB access
   - **Developer Role**: Lambda deploy, ECR push, CloudWatch read, limited S3 (test buckets only)
   - **Analyst Role**: QuickSight, Athena, Glue read-only, no write access
   - **Admin Role**: Full access (limited to 2-3 people, MFA enforced)

2. **AWS IAM Identity Center (SSO)**
   - Centralized authentication with corporate identity provider
   - Single sign-on to AWS console and CLI
   - Automatic user provisioning/deprovisioning (SCIM integration)

3. **Least Privilege Principle**
   - Each IAM role has minimum permissions required
   - Use resource-based policies to restrict access to specific buckets/tables
   - Condition keys enforce security (e.g., `aws:SecureTransport` for TLS)

4. **Multi-Factor Authentication (MFA)**
   - Required for all console access
   - Virtual MFA (Authy, Google Authenticator) or hardware tokens

5. **Resource Tagging**
   - Tag all resources with: `Environment` (dev/staging/prod), `Owner` (team name), `CostCenter`
   - IAM policies can enforce tag-based access (e.g., engineers can only access `Environment:dev`)

6. **Service Control Policies (SCPs)** (if using AWS Organizations)
   - Prevent deletion of CloudTrail logs
   - Enforce encryption for all S3 buckets
   - Deny access to certain AWS regions (data residency)

7. **Automated Access Reviews**
   - AWS Access Analyzer: Identify overly permissive IAM policies
   - AWS Config: Alert when IAM role is modified
   - Quarterly review of IAM users/roles (remove unused)

**Scalability Plan**:
- Year 1: 10 users (engineers + analysts) → Manual IAM role assignment
- Year 2: 50 users → Migrate to AWS IAM Identity Center with AD integration
- Year 3: 200 users → Automate access with Terraform, CI/CD for IAM changes

---

### Concern 2: Security of Data at Rest and in Transit

**Challenge**: Images may contain sensitive personal data (faces, documents). How do we protect data throughout its lifecycle?

**Solutions Implemented**:

#### Data at Rest Encryption

1. **S3 Buckets**:
   - **Encryption**: SSE-KMS with customer-managed key (`image-kms-key`)
   - **Bucket Policy**: Deny any unencrypted uploads
   - **Versioning**: Enabled (protect against accidental deletes)
   - **Access Logging**: All access logged to separate audit bucket

2. **DynamoDB**:
   - **Encryption**: At-rest encryption enabled (KMS)
   - **Backup Encryption**: All backups encrypted with same KMS key

3. **Amazon MSK**:
   - **Broker Storage**: EBS volumes encrypted with KMS
   - **Logs**: Kafka logs encrypted at rest

4. **CloudWatch Logs**:
   - **Encryption**: All log groups encrypted with KMS
   - **Retention**: 7 days (auto-delete old logs)

#### Data in Transit Encryption

1. **API Gateway → Lambda**:
   - **Protocol**: HTTPS only (TLS 1.2+)
   - **Certificate**: AWS-managed certificate (auto-renewed)

2. **Kafka Producers → MSK**:
   - **Protocol**: TLS on port 9092
   - **Authentication**: SASL/SCRAM (username/password over TLS)

3. **Lambda → S3**:
   - **Protocol**: HTTPS (enforced by AWS SDK)
   - **VPC Endpoint**: Private connection (no internet routing)

4. **Lambda → DynamoDB**:
   - **Protocol**: HTTPS (enforced by AWS SDK)
   - **VPC Endpoint**: Private connection

5. **Athena → S3**:
   - **Protocol**: HTTPS
   - **Encryption**: Query results encrypted with SSE-S3

#### Additional Security Measures

1. **S3 Block Public Access**: Enabled on all buckets (prevent accidental exposure)
2. **VPC Endpoints**: Lambda, MSK, and other resources use VPC endpoints (no internet gateway)
3. **Security Groups**: Restrict MSK access to Lambda security group only
4. **KMS Key Rotation**: Automatic annual rotation
5. **Secrets Manager**: Kafka credentials stored securely, rotated every 90 days

#### Compliance Mapping

| Requirement | Implementation |
|-------------|----------------|
| GDPR Art. 32 (Encryption) | KMS encryption at rest + TLS in transit |
| GDPR Art. 17 (Right to Erasure) | 7-day auto-deletion via S3 Lifecycle + DynamoDB TTL |
| HIPAA (if applicable) | BAA with AWS, encryption, audit logs |
| SOC 2 Type II | CloudTrail audit logs, access controls, monitoring |

---

### Concern 3: Scaling While Keeping Costs Low

**Challenge**: Image volume may spike unpredictably (e.g., marketing campaign). How do we scale without overspending?

**Solutions Implemented**:

#### Auto-Scaling Mechanisms

1. **Lambda**:
   - **Concurrency**: Auto-scales from 0 to 1000 concurrent executions
   - **Burst**: 3000 concurrent executions for short spikes
   - **Cost**: Pay per invocation + execution time (no idle cost)

2. **DynamoDB**:
   - **Billing Mode**: On-demand (auto-scales read/write capacity)
   - **Cost**: $1.25 per million write requests, $0.25 per million read requests
   - **Alternative**: Switch to provisioned if usage becomes predictable (50% savings)

3. **SQS**:
   - **Scaling**: Infinite queue depth, no throttling
   - **Cost**: $0.40 per million requests (negligible)

4. **MSK**:
   - **Storage Auto-Scaling**: EBS volumes expand automatically (up to 16 TB)
   - **Broker Scaling**: Manual (add brokers if CPU > 80% sustained)
   - **Cost**: Fixed cost (~$300/month for 2 brokers)

5. **S3**:
   - **Scaling**: Unlimited storage capacity
   - **Cost**: $0.023/GB-month (only pay for stored data)

#### Cost Optimization Strategies

1. **Serverless-First Architecture**
   - No EC2 instances → Zero idle cost
   - Lambda, Athena, Glue: Pay only when processing

2. **ARM64 Graviton2 Processors**
   - Lambda on ARM64: 20% cheaper than x86 ($0.0000133 vs $0.0000167 per GB-second)
   - Estimated savings: $20-30/month at 1000 images/day

3. **7-Day Auto-Deletion**
   - S3 Lifecycle: Delete objects after 7 days → Zero long-term storage cost
   - DynamoDB TTL: Auto-delete metadata → Zero long-term DynamoDB cost
   - Estimated savings: $500+/month (compared to indefinite storage)

4. **S3 Intelligent-Tiering** (Optional)
   - Automatically move infrequently accessed images to cheaper storage class
   - Cost: $0.023/GB (Standard) → $0.0125/GB (Infrequent Access)
   - Use if images accessed <1 time in 30 days

5. **Reserved Capacity for MSK** (If predictable load)
   - Reserve 2 m5.large brokers for 1 year → 50% discount
   - Cost: $300/month → $150/month

6. **Athena Query Optimization**
   - Partition data by date → Scan only relevant dates
   - Convert to Parquet → 5-10x reduction in data scanned
   - Estimated savings: $50-100/month

7. **CloudWatch Log Retention**
   - Retention: 7 days (match data retention policy)
   - Cost: $0.50/GB ingested + $0.03/GB stored
   - Savings: $20-30/month vs indefinite retention

#### Cost Monitoring & Alerts

1. **AWS Cost Explorer**
   - Daily cost by service
   - Anomaly detection: Alert if cost > 20% of baseline

2. **CloudWatch Billing Alarms**
   - Alert if monthly spend > $500

3. **Cost Allocation Tags**
   - Tag resources by environment (dev/staging/prod)
   - Track cost per environment

#### Projected Monthly Cost (1000 images/day, 5MB average)

| Service | Usage | Cost |
|---------|-------|------|
| API Gateway | 30K requests/month | $0.03 |
| Lambda Upload | 30K invocations × 1s × 512MB | $0.80 |
| Lambda Processor | 30K invocations × 10s × 1GB | $5.00 |
| Lambda Kafka Consumer | 30K invocations × 2s × 1GB | $2.00 |
| S3 Storage | 150GB average (rolling 7 days) | $3.45 |
| S3 Requests | 90K PUT + 60K GET | $0.50 |
| DynamoDB | 30K writes + 10K reads (on-demand) | $38 |
| SQS | 90K requests | $0.04 |
| MSK | 2 brokers × m5.large | $300 |
| CloudWatch | Logs + metrics | $20 |
| Athena | 100 queries × 1GB scanned | $0.50 |
| QuickSight | 5 users × $18/user | $90 |
| **TOTAL** | | **~$460/month** |

**Cost at 10K images/day**: ~$1200/month (mostly MSK fixed cost + DynamoDB scaling)

---

### Concern 4: Maintenance of Environment and Assets

**Challenge**: Engineers need to update image processing code, patch infrastructure, and respond to failures. How do we minimize operational overhead?

**Solutions Implemented**:

#### Infrastructure as Code (IaC)

1. **Tool**: Terraform or AWS CDK (choice based on team preference)
2. **Repository**: Git repo with environment folders (dev/staging/prod)
3. **Benefits**:
   - Version control all infrastructure changes
   - Reproducible deployments (rebuild in <1 hour if disaster)
   - Code review for infrastructure changes (via pull requests)
   - Rollback capability (revert to previous Git commit)

**Terraform Example Structure**:
```
infrastructure/
├── modules/
│   ├── lambda/
│   ├── s3/
│   ├── dynamodb/
│   ├── msk/
│   └── iam/
├── environments/
│   ├── dev/
│   │   └── main.tf
│   ├── staging/
│   │   └── main.tf
│   └── prod/
│       └── main.tf
└── README.md
```

#### CI/CD Pipeline for Lambda Deployment

**Tool**: GitHub Actions or AWS CodePipeline

**Workflow**:
```
1. Developer pushes code to Git → Trigger pipeline
2. Run unit tests (pytest for Python)
3. Build Docker image for Lambda
4. Push image to Amazon ECR (tagged with Git commit SHA)
5. [Staging] Update Lambda function to use new image
6. Run integration tests against staging environment
7. [Approval Gate] Manual approval required for production
8. [Production] Blue/green deployment:
   - Deploy new Lambda version with alias "blue"
   - Shift 10% traffic to "blue"
   - Monitor for errors (5 minutes)
   - If error rate < 1%, shift remaining 90% traffic
   - If error rate > 1%, rollback to "green"
```

**GitHub Actions Example** (`.github/workflows/deploy-lambda.yml`):
```yaml
name: Deploy Lambda Image Processor

on:
  push:
    branches: [main]

jobs:
  deploy:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3
      
      - name: Configure AWS credentials
        uses: aws-actions/configure-aws-credentials@v2
        with:
          role-to-assume: arn:aws:iam::ACCOUNT_ID:role/github-actions-role
          aws-region: us-east-1
      
      - name: Build Docker image
        run: |
          cd lambda/image-processor
          docker build -t lambda-image-processor:${{ github.sha }} .
      
      - name: Push to ECR
        run: |
          aws ecr get-login-password | docker login --username AWS --password-stdin ACCOUNT_ID.dkr.ecr.us-east-1.amazonaws.com
          docker tag lambda-image-processor:${{ github.sha }} ACCOUNT_ID.dkr.ecr.us-east-1.amazonaws.com/lambda-image-processor:${{ github.sha }}
          docker push ACCOUNT_ID.dkr.ecr.us-east-1.amazonaws.com/lambda-image-processor:${{ github.sha }}
      
      - name: Update Lambda function
        run: |
          aws lambda update-function-code \
            --function-name lambda-image-processor \
            --image-uri ACCOUNT_ID.dkr.ecr.us-east-1.amazonaws.com/lambda-image-processor:${{ github.sha }}
```

#### Automated Patching

1. **Lambda**:
   - **Runtime Patching**: AWS manages Python runtime security patches
   - **Container Base Image**: Rebuild monthly with latest `public.ecr.aws/lambda/python:3.11` base
   - **Dependencies**: Dependabot updates Pillow, boto3, etc.

2. **Amazon MSK**:
   - **Kafka Version**: AWS manages patches during maintenance windows
   - **Maintenance Window**: Sunday 2:00 AM - 6:00 AM UTC (low traffic)
   - **Broker Replacement**: Rolling update (one broker at a time, zero downtime)

3. **DynamoDB, S3, Athena**:
   - **Fully Managed**: AWS handles all patching (transparent to users)

#### Monitoring & Alerting for Operational Issues

**CloudWatch Alarms** (as described earlier):
- Lambda error rate > 1%
- DLQ message count > 10
- MSK disk > 80%
- DynamoDB throttling

**Incident Response Runbook**:
1. **Lambda Errors > 1%**:
   - Check CloudWatch Logs for stack traces
   - Common causes: S3 throttling, DynamoDB throttling, image format errors
   - Resolution: Increase Lambda concurrency limit, switch DynamoDB to provisioned

2. **DLQ Messages Accumulating**:
   - Query SQS DLQ to inspect failed messages
   - Common causes: Corrupted images, unsupported formats
   - Resolution: Fix Lambda code, reprocess from DLQ

3. **MSK Disk Full**:
   - Check Kafka topic retention (should be 7 days)
   - Common cause: Auto-scaling not enabled
   - Resolution: Increase EBS volume size, reduce retention

#### Backup & Disaster Recovery

1. **DynamoDB**:
   - **Point-in-Time Recovery (PITR)**: Restore to any second in last 35 days
   - **On-Demand Backups**: Before major Lambda deployments

2. **S3**:
   - **Versioning**: Enabled (restore deleted objects)
   - **Cross-Region Replication**: Optional (if multi-region DR needed)

3. **Infrastructure**:
   - **Terraform State**: Stored in S3 with versioning
   - **Rebuild Time**: <1 hour with Terraform apply

**Disaster Recovery Plan** (if entire region fails):
1. Deploy Terraform in secondary region (e.g., us-west-2)
2. Restore DynamoDB from PITR backup
3. Sync S3 from cross-region replica (if enabled)
4. Update DNS/API Gateway to point to DR region
5. Resume Kafka stream to new MSK cluster
6. **RTO**: 4 hours, **RPO**: 1 hour

---

## Cloud Best Practices Implementation

### 1. Manageability

✅ **Infrastructure as Code**: Terraform/CDK for all resources  
✅ **Centralized Logging**: CloudWatch Logs (7-day retention)  
✅ **Unified Monitoring**: CloudWatch dashboards for all services  
✅ **Automated Alerts**: SNS notifications for critical events  
✅ **Service Tags**: All resources tagged by environment, owner, cost center  

### 2. Scalability

✅ **Lambda Auto-Scaling**: 0 to 1000 concurrent executions  
✅ **DynamoDB On-Demand**: Scales read/write capacity automatically  
✅ **MSK Storage Auto-Scaling**: EBS volumes expand as needed  
✅ **S3 Unlimited Storage**: No capacity planning required  
✅ **SQS Buffering**: Absorbs traffic spikes without throttling  

### 3. Secure

✅ **Encryption at Rest**: KMS for S3, DynamoDB, MSK  
✅ **Encryption in Transit**: TLS 1.2+ for all services  
✅ **IAM Least Privilege**: Role-based access, no overly permissive policies  
✅ **MFA Enforcement**: Required for console access  
✅ **VPC Isolation**: MSK and Lambda in private subnets  
✅ **Audit Logging**: CloudTrail logs all API calls  

### 4. High Availability

✅ **Multi-AZ**: MSK (2 brokers), DynamoDB (3 AZs), S3 (cross-AZ replication)  
✅ **Lambda Regional**: Automatically distributed across AZs  
✅ **No Single Point of Failure**: All components redundant  
✅ **S3 Durability**: 99.999999999% (11 nines)  

### 5. Elastic

✅ **Lambda**: Scales from 0 to 1000+ concurrent (no pre-provisioning)  
✅ **DynamoDB On-Demand**: Pay per request, no capacity planning  
✅ **SQS**: Infinite queue depth  

### 6. Fault Tolerant & Disaster Recovery

✅ **Dead Letter Queue**: Capture failed processing for manual retry  
✅ **SQS Retries**: 3 automatic retries before DLQ  
✅ **S3 Versioning**: Restore deleted objects  
✅ **DynamoDB PITR**: Restore to any point in last 35 days  
✅ **Cross-Region Replication**: Optional for critical data  
✅ **IaC Rebuild**: Entire stack in <1 hour  

### 7. Efficient

✅ **Serverless**: No idle compute resources  
✅ **ARM64**: 20% cheaper Lambda execution  
✅ **7-Day Auto-Delete**: Zero long-term storage cost  
✅ **Pay-per-Use**: Lambda, Athena, DynamoDB on-demand  

### 8. Low Latency

✅ **VPC Endpoints**: Private connection to S3/DynamoDB (no internet routing)  
✅ **Regional Deployment**: Single-region for low latency  
✅ **S3 Transfer Acceleration**: Optional for global users  
✅ **CloudFront CDN**: Optional for serving processed images  

### 9. Least Privilege

✅ **IAM Roles**: Each service has minimum required permissions  
✅ **Resource ARNs**: Policies scoped to specific buckets/tables  
✅ **Condition Keys**: Enforce TLS, source IP restrictions  
✅ **No Wildcard Permissions**: Explicit Allow for each action  

---

## Data Flow Scenarios

### Scenario 1: Web API Image Upload

1. **User** uploads 2MB JPEG via POST to `https://api.example.com/upload`
2. **API Gateway** validates API key, invokes Lambda
3. **Lambda Upload Handler**:
   - Validates image format (JPEG ✓)
   - Generates `image_id = "a1b2c3d4-e5f6-7890-abcd-ef1234567890"`
   - Uploads to S3: `s3://images-raw/2026/06/28/a1b2c3d4.jpg` (SSE-KMS)
   - Writes to DynamoDB: `{image_id, upload_timestamp, source: "api", status: "uploaded", ttl: timestamp + 7 days}`
4. **S3 Event** triggers ObjectCreated notification → SQS queue
5. **Lambda Image Processor** polls SQS:
   - Downloads image from S3
   - Resizes to 800x600 (Pillow)
   - Uploads to S3: `s3://images-processed/2026/06/28/a1b2c3d4_processed.jpg`
   - Updates DynamoDB: `status = "completed"`
   - Deletes SQS message
6. **7 Days Later**:
   - S3 Lifecycle deletes both raw and processed images
   - DynamoDB TTL deletes metadata record

**Latency Breakdown**:
- API Gateway → Lambda: 5ms
- Lambda validation + S3 upload: 200ms
- SQS trigger → Lambda: 1s (polling interval)
- Lambda processing: 5s (download + transform + upload)
- DynamoDB write: 10ms
- **Total**: ~6 seconds from upload to completed

---

### Scenario 2: Kafka Stream Processing

1. **Company Engineer** produces message to Kafka topic:
   ```json
   {
     "image_id": "k1k2k3k4-k5k6-k7k8-k9k0-k1k2k3k4k5k6",
     "image_data": "<base64-encoded JPEG>",
     "metadata": {"source": "sensor_camera", "location": "warehouse_1"}
   }
   ```
2. **Amazon MSK** receives message on topic `image-uploads`
3. **Lambda Kafka Consumer** polls MSK (batch size: 10):
   - Decodes base64 image data
   - Uploads to S3: `s3://images-raw/2026/06/28/k1k2k3k4.jpg`
   - Writes to DynamoDB: `{image_id, upload_timestamp, source: "kafka", status: "uploaded", ttl: timestamp + 7 days}`
   - Commits Kafka offset
4. **From here, same flow as Scenario 1**:
   - S3 event → SQS → Lambda processor → S3 processed + DynamoDB update

**Latency Breakdown**:
- Kafka produce: 10ms
- MSK commit: 5ms
- Lambda poll: 1s
- Lambda S3 upload: 200ms
- Processing: 5s
- **Total**: ~6 seconds

---

### Scenario 3: Analyst Queries Dashboard

1. **Analyst** opens QuickSight dashboard "Daily Upload Trends"
2. **QuickSight** queries Athena:
   ```sql
   SELECT 
     DATE(FROM_UNIXTIME(upload_timestamp)) AS date,
     source,
     COUNT(*) AS count
   FROM image_metadata
   WHERE upload_timestamp > UNIX_TIMESTAMP(CURRENT_DATE - INTERVAL '7' DAY)
   GROUP BY 1, 2
   ORDER BY 1 DESC;
   ```
3. **Athena** queries Glue catalog for schema
4. **Athena** scans S3 metadata (partitioned by date)
5. **Athena** returns results (cached for 24 hours)
6. **QuickSight** renders bar chart

**Latency**: 2-5 seconds (first query), <1 second (cached)

---

### Scenario 4: Failed Processing Retry

1. **Lambda Processor** fails due to corrupted image
2. **SQS** retries message (attempt 2 of 3)
3. **Lambda** fails again (same error)
4. **SQS** retries message (attempt 3 of 3)
5. **Lambda** fails third time
6. **SQS** moves message to Dead Letter Queue
7. **CloudWatch Alarm** triggers: "DLQ count > 10"
8. **SNS** sends email to engineers: "10 images failed processing"
9. **Engineer** queries DLQ:
   ```bash
   aws sqs receive-message --queue-url https://sqs.us-east-1.amazonaws.com/ACCOUNT_ID/image-processing-dlq
   ```
10. **Engineer** downloads image from S3, inspects (corrupted EXIF data)
11. **Engineer** fixes Lambda code to handle this edge case
12. **Engineer** re-queues messages from DLQ to main queue (after fix deployed)

---

## Security Architecture

### Defense in Depth (Layered Security)

```
┌─────────────────────────────────────────────────────────────────┐
│ Layer 1: NETWORK (VPC, Security Groups, Private Subnets)       │
├─────────────────────────────────────────────────────────────────┤
│ Layer 2: AUTHENTICATION (IAM, MFA, API Keys, SASL/SCRAM)       │
├─────────────────────────────────────────────────────────────────┤
│ Layer 3: AUTHORIZATION (IAM Policies, Bucket Policies)         │
├─────────────────────────────────────────────────────────────────┤
│ Layer 4: ENCRYPTION (TLS in transit, KMS at rest)              │
├─────────────────────────────────────────────────────────────────┤
│ Layer 5: MONITORING (CloudTrail, CloudWatch, Config)           │
├─────────────────────────────────────────────────────────────────┤
│ Layer 6: DATA LIFECYCLE (7-day auto-purge for compliance)      │
└─────────────────────────────────────────────────────────────────┘
```

### Threat Model & Mitigations

| Threat | Mitigation |
|--------|------------|
| **Unauthorized API access** | API keys + rate limiting + WAF |
| **Data exfiltration** | IAM least privilege + CloudTrail audit + S3 Block Public Access |
| **Man-in-the-middle attack** | TLS 1.2+ for all services + VPC endpoints |
| **Insider threat** | MFA + audit logs + role-based access |
| **Ransomware** | S3 versioning + DynamoDB PITR + immutable backups |
| **Credential theft** | Secrets Manager rotation + no hardcoded secrets |
| **DDoS attack** | API Gateway throttling + WAF rate limits |
| **Compliance violation** | Auto-delete after 7 days + CloudTrail audit |

---

## Cost Analysis

### Monthly Cost Estimate (1000 images/day)

| Service | Monthly Usage | Unit Cost | Total Cost |
|---------|---------------|-----------|------------|
| **API Gateway** | 30,000 requests | $3.50/M | $0.11 |
| **Lambda (upload)** | 30K invocations × 1s × 512MB | $0.0000133/GB-s | $0.80 |
| **Lambda (processor)** | 30K invocations × 10s × 1GB | $0.0000133/GB-s | $5.00 |
| **Lambda (Kafka)** | 30K invocations × 2s × 1GB | $0.0000133/GB-s | $2.00 |
| **S3 Storage** | 150GB avg (rolling 7d) | $0.023/GB | $3.45 |
| **S3 Requests** | 90K PUT + 60K GET | $0.005/1K + $0.0004/1K | $0.47 |
| **DynamoDB** | 30K writes + 10K reads | $1.25/M + $0.25/M | $38.00 |
| **SQS** | 90K requests | $0.40/M | $0.04 |
| **MSK** | 2 × m5.large × 730 hrs | $0.21/hr | $306.60 |
| **CloudWatch** | Logs (5GB) + metrics | $2.50 + $10 | $12.50 |
| **Athena** | 100 queries × 1GB | $5/TB | $0.50 |
| **QuickSight** | 5 users | $18/user | $90.00 |
| **KMS** | 100K requests | $0.03/10K | $0.30 |
| **Data Transfer** | 150GB out (minimal) | $0.09/GB | $13.50 |
| **TOTAL** | | | **$473/month** |

### Cost Scaling

| Volume (images/day) | Monthly Cost | Cost per Image |
|---------------------|--------------|----------------|
| 100 | $350 | $1.17 |
| 1,000 | $473 | $0.016 |
| 10,000 | $1,200 | $0.004 |
| 100,000 | $4,500 | $0.0015 |

**Key Insight**: Cost per image decreases with scale due to MSK fixed cost amortization.

### Cost Optimization Recommendations

1. **Switch to DynamoDB Provisioned** (if usage predictable):
   - Savings: 30-50% vs on-demand
   - Example: 1 WCU + 1 RCU = $0.47/month (vs $38 on-demand for 30K writes)

2. **MSK Reserved Instances** (1-year commit):
   - Savings: 50% ($306 → $153/month)

3. **S3 Intelligent-Tiering** (if access patterns vary):
   - Savings: 30-50% on storage

4. **Convert to Parquet for Athena**:
   - Reduce data scanned by 80% → $0.10 per 100 queries (vs $0.50)

**Potential Monthly Cost with All Optimizations**: $250-300 (vs $473 baseline)

---

## Operational Procedures

### Deployment Process

1. **Development**:
   - Branch off `main` to feature branch
   - Develop Lambda code locally (Python + Pillow)
   - Test with sample images

2. **Testing**:
   - Run unit tests: `pytest tests/`
   - Push to GitHub → CI pipeline runs tests
   - Deploy to `dev` environment

3. **Staging**:
   - Merge to `staging` branch
   - CI/CD deploys to staging environment
   - Run integration tests (upload 100 test images, verify processing)

4. **Production**:
   - Create pull request: `staging → main`
   - Code review by 2 engineers
   - Approval gate in GitHub Actions
   - Blue/green deployment to production
   - Monitor CloudWatch for 10 minutes
   - Rollback if error rate > 1%

### Troubleshooting Guide

#### Issue: High Lambda Error Rate

**Symptoms**:
- CloudWatch alarm: "Lambda errors > 1%"
- DLQ messages accumulating

**Diagnosis**:
```bash
# Check Lambda logs
aws logs tail /aws/lambda/lambda-image-processor --follow

# Common errors:
# - "S3 SlowDown" → S3 throttling
# - "PIL.UnidentifiedImageError" → Corrupted image
# - "DynamoDB ThrottlingException" → DynamoDB throttling
```

**Resolution**:
- **S3 throttling**: Increase Lambda concurrency gradually, enable S3 Transfer Acceleration
- **Corrupted images**: Add validation in upload handler, reject invalid formats
- **DynamoDB throttling**: Switch to provisioned capacity or increase on-demand limits

---

#### Issue: MSK Disk Full

**Symptoms**:
- CloudWatch alarm: "MSK disk > 80%"
- Kafka producer errors: "Topic not available"

**Diagnosis**:
```bash
# Check disk usage
aws kafka describe-cluster --cluster-arn <ARN>

# Check topic retention
kafka-configs.sh --describe --bootstrap-server <MSK_ENDPOINT> --entity-type topics --entity-name image-uploads
```

**Resolution**:
- **Short-term**: Increase EBS volume size manually
- **Long-term**: Enable MSK storage auto-scaling, reduce retention to 7 days

---

#### Issue: Athena Query Timeout

**Symptoms**:
- QuickSight shows "Query exceeded timeout"
- Athena query runs > 30 minutes

**Diagnosis**:
```sql
-- Check data scanned
SELECT * FROM image_metadata LIMIT 10; -- If > 1GB scanned, partitioning issue
```

**Resolution**:
- **Add partitioning**: Glue crawler should partition by date
- **Convert to Parquet**: Run Glue ETL job to convert JSON → Parquet
- **Use LIMIT**: QuickSight queries should use WHERE clause with date filter

---

## Assumptions & Constraints

### Assumptions

1. **Image Size**: Average 2-5MB (max 10MB enforced by API Gateway)
2. **Processing Time**: <30 seconds per image (simple transformations)
3. **Volume**: 1000 images/day baseline, 2000/day peak
4. **Kafka Topic**: Single topic `image-uploads` with JSON payload
5. **Region**: Single AWS region deployment (us-east-1 or customer preference)
6. **Compliance**: 7-day retention meets all regulatory requirements (GDPR, etc.)
7. **Authentication**: API Gateway auth handled externally (OAuth/API keys)
8. **Network**: Engineers have VPN or Direct Connect for MSK management
9. **Existing Code**: Python/Node.js/Go, can be containerized for Lambda
10. **BI Users**: 5-20 analysts, <100 Athena queries/day

### Constraints

1. **Lambda Timeout**: Max 15 minutes (cannot process videos > 1GB)
2. **Lambda Concurrency**: Default 1000 (can request increase to 3000)
3. **S3 Bucket Limit**: 100 buckets per account (use prefixes, not separate buckets)
4. **DynamoDB Item Size**: Max 400KB per item (store large metadata in S3)
5. **MSK Minimum**: 2 brokers required for high availability
6. **Athena Query Timeout**: 30 minutes max (optimize queries with partitioning)
7. **Regional**: No multi-region replication (add if needed for DR)

---

## Conclusion

This AWS architecture provides a **secure, scalable, and cost-effective** solution for image processing with:

✅ **Dual Ingestion**: Web API + Kafka stream  
✅ **Auto-Scaling**: Lambda + DynamoDB on-demand  
✅ **7-Day Compliance**: S3 Lifecycle + DynamoDB TTL  
✅ **BI Analytics**: Glue + Athena + QuickSight  
✅ **Security**: Encryption at rest/transit, IAM least privilege  
✅ **Cost-Optimized**: ~$473/month at 1000 images/day  
✅ **Operationally Simple**: Managed services, IaC, CI/CD  

The architecture is **production-ready** and can be deployed in 1-2 weeks with proper testing.

---

**Next Steps**:
1. Review diagrams with stakeholders
2. Deploy POC environment (Terraform)
3. Migrate sample image processing code
4. Load testing (simulate 1000 images/day)
5. Security audit (IAM policies, encryption)
6. Production go-live

**Document Version**: 1.0  
**Last Updated**: June 28, 2026  
**Author**: Cloud Architecture Team

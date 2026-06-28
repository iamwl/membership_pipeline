# Design 2: AWS Image Processing Architecture (Mermaid Diagram)

## System Overview

This Mermaid diagram can be rendered in GitHub, GitLab, or any Mermaid-compatible viewer.

## Complete Architecture Diagram

```mermaid
graph TB
    subgraph "INGESTION SOURCES"
        Users[Users<br/>Web Upload]
        Engineers[Company Engineers<br/>Kafka Stream]
    end

    subgraph "AWS CLOUD"
        subgraph "INGESTION LAYER"
            APIGW[API Gateway<br/>HTTPS/TLS 1.2+<br/>WAF Protection]
            LambdaUpload[Lambda: Upload Handler<br/>Validate & Store]
            MSK[Amazon MSK<br/>Managed Kafka<br/>2 Brokers m5.large<br/>TLS Encryption]
            LambdaKafka[Lambda: Kafka Consumer<br/>Poll & Store]
        end

        subgraph "STORAGE LAYER"
            S3Raw[S3: images-raw/<br/>SSE-KMS Encryption<br/>Lifecycle: 7-day DELETE]
            SQS[Amazon SQS<br/>image-processing-queue<br/>Visibility: 15 min<br/>DLQ enabled]
            DLQ[SQS: Dead Letter Queue<br/>Failed processing]
        end

        subgraph "PROCESSING LAYER"
            ECR[Amazon ECR<br/>Lambda Container Images<br/>Docker Registry]
            LambdaProcessor[Lambda: Image Processor<br/>Memory: 1024MB<br/>Timeout: 15 min<br/>ARM64 Graviton2<br/>Transform/Resize/Convert]
        end

        subgraph "OUTPUT STORAGE"
            S3Processed[S3: images-processed/<br/>SSE-KMS Encryption<br/>Lifecycle: 7-day DELETE]
            DynamoDB[DynamoDB: ImageMetadata<br/>PK: image_id<br/>TTL: upload_time + 7d<br/>On-demand billing]
        end

        subgraph "ANALYTICS LAYER"
            Glue[AWS Glue<br/>Data Catalog<br/>Crawler auto-discover]
            Athena[Amazon Athena<br/>Serverless SQL<br/>Query S3 & DynamoDB]
            QuickSight[Amazon QuickSight<br/>BI Dashboards<br/>SPICE Engine]
        end

        subgraph "SECURITY & MONITORING"
            KMS[AWS KMS<br/>Customer Managed Keys<br/>Encrypt S3/DDB/MSK]
            Secrets[Secrets Manager<br/>Kafka Credentials<br/>API Keys]
            IAM[AWS IAM<br/>Role-Based Access<br/>Least Privilege<br/>MFA Enforced]
            CloudWatch[CloudWatch<br/>Metrics/Logs/Alarms<br/>7-day Retention]
            CloudTrail[CloudTrail<br/>Audit Logs<br/>API Calls]
            XRay[AWS X-Ray<br/>Distributed Tracing]
        end
    end

    %% FLOW: Web API Upload Path
    Users -->|HTTPS| APIGW
    APIGW -->|Invoke| LambdaUpload
    LambdaUpload -->|PUT Object| S3Raw

    %% FLOW: Kafka Stream Path
    Engineers -->|TLS| MSK
    MSK -->|Poll Events| LambdaKafka
    LambdaKafka -->|PUT Object| S3Raw

    %% FLOW: Processing Path
    S3Raw -->|S3 Event| SQS
    SQS -->|Poll Messages| LambdaProcessor
    ECR -->|Pull Container| LambdaProcessor
    LambdaProcessor -->|Upload Transformed| S3Processed
    LambdaProcessor -->|Write Metadata| DynamoDB
    LambdaProcessor -->|Failed Processing| DLQ

    %% FLOW: Analytics Path
    S3Processed -->|Scan Data| Glue
    DynamoDB -->|Scan Metadata| Glue
    Glue -->|Catalog Schema| Athena
    Athena -->|SQL Queries| QuickSight
    QuickSight -->|Dashboards| Users

    %% Security Connections
    KMS -->|Encrypt| S3Raw
    KMS -->|Encrypt| S3Processed
    KMS -->|Encrypt| DynamoDB
    KMS -->|Encrypt| MSK
    Secrets -->|Credentials| MSK
    Secrets -->|Credentials| APIGW
    IAM -->|Authorization| LambdaUpload
    IAM -->|Authorization| LambdaKafka
    IAM -->|Authorization| LambdaProcessor
    IAM -->|Authorization| QuickSight
    CloudWatch -->|Monitor| LambdaProcessor
    CloudWatch -->|Monitor| MSK
    CloudTrail -->|Audit| IAM
    XRay -->|Trace| LambdaProcessor

    style Users fill:#e1f5ff
    style Engineers fill:#e1f5ff
    style APIGW fill:#ff9900
    style MSK fill:#ff9900
    style S3Raw fill:#569A31
    style S3Processed fill:#569A31
    style LambdaProcessor fill:#FF9900
    style DynamoDB fill:#4053D6
    style QuickSight fill:#e8720d
    style KMS fill:#d22029
    style IAM fill:#d22029
```

## Data Flow Sequence Diagram

### Flow 1: Web API Upload & Processing

```mermaid
sequenceDiagram
    actor User
    participant API as API Gateway
    participant LU as Lambda Upload
    participant S3R as S3 Raw
    participant SQS as SQS Queue
    participant LP as Lambda Processor
    participant S3P as S3 Processed
    participant DDB as DynamoDB

    User->>API: POST /upload (image)
    API->>LU: Invoke with image data
    LU->>LU: Validate image format
    LU->>LU: Generate image_id (UUID)
    LU->>S3R: PUT image (SSE-KMS)
    S3R-->>LU: Success
    LU-->>API: 200 OK (image_id)
    API-->>User: Upload successful
    
    S3R->>SQS: ObjectCreated event
    SQS->>LP: Poll message
    LP->>S3R: GET image
    LP->>LP: Transform (resize, crop, convert)
    LP->>S3P: PUT transformed image
    LP->>DDB: PUT metadata (image_id, status, ttl)
    LP->>SQS: Delete message
    
    Note over DDB: TTL set to upload_time + 7 days
    Note over S3R,S3P: Lifecycle policy: DELETE after 7 days
```

### Flow 2: Kafka Stream Processing

```mermaid
sequenceDiagram
    actor Engineer
    participant Kafka as Kafka Producer
    participant MSK as Amazon MSK
    participant LK as Lambda Kafka Consumer
    participant S3R as S3 Raw
    participant SQS as SQS Queue
    participant LP as Lambda Processor

    Engineer->>Kafka: Produce image message
    Kafka->>MSK: Send to topic (TLS)
    MSK->>LK: Trigger Lambda (batch)
    LK->>LK: Decode Kafka message
    LK->>LK: Extract image data
    LK->>S3R: PUT image (SSE-KMS)
    S3R-->>LK: Success
    LK->>MSK: Commit offset
    
    Note over S3R,LP: From here, same flow as Web API
    S3R->>SQS: ObjectCreated event
    SQS->>LP: Trigger processing
```

### Flow 3: Analytics Query

```mermaid
sequenceDiagram
    actor Analyst
    participant QS as QuickSight
    participant Athena as Athena
    participant Glue as Glue Catalog
    participant S3P as S3 Processed
    participant DDB as DynamoDB

    Analyst->>QS: Open dashboard
    QS->>Athena: Execute SQL query
    Athena->>Glue: Get table schema
    Glue-->>Athena: Return schema
    Athena->>S3P: Scan partitioned data
    Athena->>DDB: Query metadata
    S3P-->>Athena: Return data
    DDB-->>Athena: Return metadata
    Athena->>Athena: Join & aggregate
    Athena-->>QS: Return results
    QS-->>Analyst: Display visualization
```

## Network Architecture Diagram

```mermaid
graph TB
    subgraph "AWS VPC (10.0.0.0/16)"
        subgraph "PUBLIC SUBNETS (10.0.1.0/24, 10.0.2.0/24)"
            APIGW2[API Gateway<br/>Regional Endpoint]
            NAT[NAT Gateways<br/>2 AZs]
        end

        subgraph "PRIVATE SUBNETS (10.0.10.0/24, 10.0.11.0/24)"
            MSK2[Amazon MSK<br/>Kafka Brokers]
            Lambda2[Lambda Functions<br/>VPC Attached]
            VPCE[VPC Endpoints<br/>S3, DynamoDB, Secrets]
        end

        subgraph "SECURITY GROUPS"
            SG_MSK[MSK SG<br/>Port 9092 TLS<br/>Source: Lambda SG]
            SG_Lambda[Lambda SG<br/>Port 443 HTTPS<br/>Dest: VPC Endpoints]
            SG_VPCE[VPC Endpoint SG<br/>Port 443 HTTPS<br/>Source: Lambda SG]
        end
    end

    Internet[Internet]
    Users2[Users]

    Users2 -->|HTTPS| Internet
    Internet -->|443| APIGW2
    Lambda2 -->|443| VPCE
    Lambda2 -->|9092| MSK2
    Lambda2 -.->|NAT for external APIs| NAT
    NAT -->|Route| Internet

    SG_Lambda -.->|Controls| Lambda2
    SG_MSK -.->|Controls| MSK2
    SG_VPCE -.->|Controls| VPCE

    style MSK2 fill:#ff9900
    style Lambda2 fill:#ff9900
    style VPCE fill:#569A31
```

## Cost Architecture Diagram

```mermaid
graph LR
    subgraph "COST OPTIMIZATION STRATEGY"
        A[Serverless<br/>Lambda/Athena<br/>Pay per use] --> B[Cost Savings]
        C[ARM64 Graviton2<br/>20% cheaper] --> B
        D[7-day Auto-delete<br/>Zero long-term storage] --> B
        E[DynamoDB On-demand<br/>No over-provisioning] --> B
        F[CloudWatch 7d Logs<br/>Reduced retention] --> B
        G[MSK Reserved<br/>50% savings] --> B
        H[S3 Lifecycle<br/>Intelligent-Tiering] --> B
    end

    style B fill:#90EE90
```

## Security Layered Architecture

```mermaid
graph TB
    subgraph "DEFENSE IN DEPTH"
        L1[Layer 1: Network<br/>VPC, Security Groups<br/>Private Subnets, VPC Endpoints]
        L2[Layer 2: Authentication<br/>IAM Roles, MFA<br/>API Keys, SASL/SCRAM]
        L3[Layer 3: Authorization<br/>IAM Policies<br/>S3 Bucket Policies<br/>Least Privilege]
        L4[Layer 4: Encryption<br/>TLS in Transit<br/>KMS at Rest<br/>SSE-KMS]
        L5[Layer 5: Monitoring<br/>CloudTrail Audit<br/>CloudWatch Alarms<br/>Config Compliance]
        L6[Layer 6: Data Lifecycle<br/>7-day Auto-purge<br/>Privacy Compliance]
    end

    L1 --> L2 --> L3 --> L4 --> L5 --> L6

    style L1 fill:#ffcccc
    style L2 fill:#ffddcc
    style L3 fill:#ffeecc
    style L4 fill:#ffffcc
    style L5 fill:#eeffcc
    style L6 fill:#ccffcc
```

## Disaster Recovery Architecture

```mermaid
graph LR
    subgraph "PRIMARY REGION (us-east-1)"
        P1[S3 Buckets]
        P2[DynamoDB]
        P3[Lambda Code in ECR]
        P4[IaC in Git]
    end

    subgraph "DISASTER RECOVERY"
        DR1[S3 Cross-Region<br/>Replication]
        DR2[DynamoDB<br/>On-demand Backup]
        DR3[ECR Image<br/>Versioning]
        DR4[Terraform/CDK<br/>Rebuild Stack]
    end

    subgraph "SECONDARY REGION (us-west-2)"
        S1[S3 Replica]
        S2[DynamoDB Restore]
        S3[Deploy from Git]
    end

    P1 -.->|CRR| DR1
    DR1 -.-> S1
    P2 -.->|Backup| DR2
    DR2 -.->|Restore| S2
    P3 -.->|Version Tag| DR3
    P4 -.->|Deploy| DR4
    DR4 -.-> S3

    style DR1 fill:#ffd700
    style DR2 fill:#ffd700
    style DR3 fill:#ffd700
    style DR4 fill:#ffd700
```

## Monitoring & Alerting Flow

```mermaid
graph TB
    subgraph "METRICS SOURCES"
        M1[Lambda Metrics<br/>Invocations, Errors, Duration]
        M2[S3 Metrics<br/>Object Count, Size, Requests]
        M3[DynamoDB Metrics<br/>RCU/WCU, Throttles]
        M4[MSK Metrics<br/>CPU, Disk, Lag]
        M5[SQS Metrics<br/>Queue Depth, DLQ Count]
    end

    subgraph "MONITORING LAYER"
        CW[CloudWatch<br/>Aggregate Metrics]
        X[X-Ray<br/>Tracing]
    end

    subgraph "ALERTING"
        Alarm1[Alarm: Lambda Error > 1%]
        Alarm2[Alarm: DLQ Count > 10]
        Alarm3[Alarm: MSK Disk > 80%]
        SNS[SNS Topic<br/>Email/Slack/PagerDuty]
    end

    M1 --> CW
    M2 --> CW
    M3 --> CW
    M4 --> CW
    M5 --> CW
    M1 --> X
    
    CW --> Alarm1
    CW --> Alarm2
    CW --> Alarm3
    Alarm1 --> SNS
    Alarm2 --> SNS
    Alarm3 --> SNS

    style SNS fill:#ff6666
```

## Notes

- All diagrams can be rendered on GitHub README or in Mermaid Live Editor
- For presentation purposes, export these as PNG/SVG from Mermaid tools
- Diagrams show both logical architecture and data flow patterns
- Security is integrated at every layer (defense in depth)

## Rendering Instructions

1. **GitHub/GitLab**: These diagrams render automatically in Markdown
2. **VS Code**: Install "Markdown Preview Mermaid Support" extension
3. **Online**: Use https://mermaid.live to render and export
4. **Draw.io**: Use "Insert > Advanced > Mermaid" to import

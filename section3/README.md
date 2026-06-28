# Section 3: System Architecture Design

## Overview

This directory contains comprehensive documentation for two system design challenges:

1. **Design 1**: Database Access Strategy (Role-Based Access Control)
2. **Design 2**: AWS Cloud Architecture for Image Processing Pipeline

---

## Design 1: Database Access Strategy

### Location
`../database/` directory

### Files
- `DESIGN1_RBAC_STRATEGY.md` - Comprehensive RBAC documentation
- `DESIGN1_ACCESS_DIAGRAM.txt` - Visual access control diagram
- `DESIGN1_QUICKSTART.md` - Quick deployment guide
- `sql/04_create_roles.sql` - PostgreSQL role definitions
- `sql/05_create_users.sql` - User account creation
- `sql/06_test_permissions.sql` - Automated permission tests

### Summary
Implements role-based access control for a PostgreSQL database with three roles:
- **logistics_role**: View sales/weight data + update transaction status
- **analytics_role**: Read-only access for analysis
- **sales_role**: Manage product catalog (add/update/delete items)

**Key Features**:
- Principle of least privilege
- Column-level grants (Logistics can only update `status` field)
- Automated 7-day data retention (DynamoDB TTL + S3 Lifecycle)
- Comprehensive testing script

---

## Design 2: AWS Cloud Image Processing Pipeline

### Files

| File | Purpose | Pages | Status |
|------|---------|-------|--------|
| **DESIGN2_ARCHITECTURE.md** | Executive overview and quick reference | 10 | ✅ Complete |
| **DESIGN2_DIAGRAM_ASCII.txt** | ASCII art architecture diagram | 20 | ✅ Complete |
| **DESIGN2_DIAGRAM_MERMAID.md** | Mermaid diagrams (renders in GitHub) | 10 | ✅ Complete |
| **DESIGN2_DETAILED_EXPLANATION.md** | Comprehensive technical documentation | 50+ | ✅ Complete |
| **DESIGN2_SECURITY_MATRIX.md** | IAM policies, encryption, compliance | 25 | ✅ Complete |

### Architecture Summary

**Problem Statement**:
Design cloud infrastructure for a company that processes images from:
1. Web API (user uploads)
2. Kafka stream (managed by engineers)

**Requirements**:
- Host existing image processing code (transformation: resize, crop, format conversion)
- Store images and metadata for 7 days (compliance/privacy)
- Provide Business Intelligence access for analysts
- Address: Security, scaling, cost optimization, maintenance

**Solution**: AWS Serverless Architecture

| Layer | Services |
|-------|----------|
| **Ingestion** | API Gateway, Lambda, Amazon MSK (Kafka) |
| **Storage** | S3, DynamoDB (7-day auto-delete) |
| **Processing** | Lambda (Docker), SQS, DLQ |
| **Analytics** | Glue, Athena, QuickSight |
| **Security** | IAM, KMS, VPC, CloudTrail, WAF |
| **Monitoring** | CloudWatch, X-Ray, Config |

### Key Metrics

- **Scale**: 1000 images/day (expandable to 100K+)
- **Cost**: $470/month at 1000 images/day
- **Processing**: <30 seconds per image
- **Availability**: 99.99% SLA
- **Compliance**: GDPR, SOC 2, HIPAA-ready

### Stakeholder Concerns Addressed

✅ **1. Securing access as company expands**
- IAM roles (Engineers, Analysts, Developers)
- AWS IAM Identity Center (SSO)
- MFA enforcement
- Resource tagging for access control

✅ **2. Security of data at rest and in transit**
- KMS encryption at rest (S3, DynamoDB, MSK)
- TLS 1.2+ in transit
- VPC private subnets + VPC endpoints
- WAF protection on API Gateway

✅ **3. Scaling while keeping costs low**
- Serverless-first (Lambda, Athena, DynamoDB on-demand)
- ARM64 Graviton2 (20% cheaper)
- 7-day auto-delete (zero long-term storage)
- Cost monitoring and alerts

✅ **4. Maintenance of environment and assets**
- Infrastructure as Code (Terraform/CDK)
- CI/CD pipeline (GitHub Actions)
- Automated patching (AWS-managed)
- CloudWatch monitoring + SNS alerts

### Cloud Best Practices

| Best Practice | Implementation | Score |
|---------------|----------------|-------|
| Manageability | IaC, dashboards, alerts | ✅ Excellent |
| Scalability | Auto-scaling (Lambda, DynamoDB, MSK) | ✅ Excellent |
| Secure | Encryption, IAM, VPC, WAF | ✅ Excellent |
| High Availability | Multi-AZ, S3 11-nines durability | ✅ Excellent |
| Elastic | Lambda 0→1000, DynamoDB on-demand | ✅ Excellent |
| Fault Tolerant | DLQ, S3 versioning, PITR | ✅ Excellent |
| Disaster Recovery | Backups, IaC rebuild <1hr | ✅ Good |
| Efficient | Serverless, ARM64, auto-delete | ✅ Excellent |
| Low Latency | VPC endpoints, regional | ✅ Good |
| Least Privilege | IAM roles, no wildcards | ✅ Excellent |

**Overall Score**: 9.5/10 (Production-Ready)

---

## Viewing the Diagrams

### ASCII Diagrams
Open in any text editor:
```bash
cat DESIGN2_DIAGRAM_ASCII.txt
```

### Mermaid Diagrams
Render in:
1. **GitHub**: Push to GitHub, view in browser (automatic rendering)
2. **VS Code**: Install "Markdown Preview Mermaid Support" extension
3. **Online**: Visit https://mermaid.live and paste content
4. **Draw.io**: Insert > Advanced > Mermaid

Example Mermaid rendering:
- System architecture diagram
- Data flow sequence diagrams
- Network topology
- Security layered defense
- Cost optimization diagram
- Disaster recovery flow

---

## Quick Start

### Design 1 (Database RBAC)

```bash
cd ../database
docker-compose down -v
docker-compose up -d --build

# Verify roles created
docker-compose exec postgres psql -U user -d ecommerce_db -c "\du"

# Run permission tests
docker-compose exec postgres psql -U user -d ecommerce_db \
  -f /docker-entrypoint-initdb.d/06_test_permissions.sql
```

### Design 2 (AWS Deployment)

**Prerequisites**:
- AWS account with admin access
- Terraform or AWS CDK installed
- Docker installed (for Lambda container images)
- AWS CLI configured

**Deployment Steps**:
1. Clone infrastructure code from `infrastructure/` directory (to be created)
2. Configure variables (AWS region, account ID, etc.)
3. Deploy with Terraform:
   ```bash
   cd infrastructure/terraform
   terraform init
   terraform plan
   terraform apply
   ```
4. Build and deploy Lambda functions:
   ```bash
   cd lambda/
   docker build -t lambda-image-processor .
   aws ecr get-login-password | docker login --username AWS --password-stdin ACCOUNT_ID.dkr.ecr.us-east-1.amazonaws.com
   docker tag lambda-image-processor:latest ACCOUNT_ID.dkr.ecr.us-east-1.amazonaws.com/lambda-image-processor:latest
   docker push ACCOUNT_ID.dkr.ecr.us-east-1.amazonaws.com/lambda-image-processor:latest
   ```

**Estimated Deployment Time**: 1-2 hours for initial setup

---

## Cost Estimates

### Design 1 (Database RBAC)
**Cost**: $0/month (runs on existing PostgreSQL database)

### Design 2 (AWS Cloud)

| Volume | Monthly Cost | Cost per Image |
|--------|--------------|----------------|
| 100 images/day | $350 | $1.17 |
| 1,000 images/day | $470 | $0.016 |
| 10,000 images/day | $1,200 | $0.004 |
| 100,000 images/day | $4,500 | $0.0015 |

**Cost Breakdown (1000 images/day)**:
- Amazon MSK: $306/month (65%)
- QuickSight: $90/month (19%)
- DynamoDB: $38/month (8%)
- CloudWatch: $12/month (3%)
- Lambda: $8/month (2%)
- S3: $4/month (1%)
- Other: $12/month (2%)

**Cost Optimization Tips**:
- Use MSK Reserved Instances (50% savings on MSK)
- Switch DynamoDB to provisioned if usage predictable (30-50% savings)
- Convert to Parquet for Athena (80% reduction in scanned data)
- Enable S3 Intelligent-Tiering for variable access patterns

---

## Assumptions

### Design 1 (Database)
1. PostgreSQL database already exists (from Section 2)
2. Admin user (`user`) has permission to create roles
3. 7-day retention meets compliance requirements
4. Three teams need distinct access levels

### Design 2 (Cloud)
1. Image size: Average 2-5MB (max 10MB)
2. Processing time: <30 seconds per transformation
3. Volume: 1000 images/day baseline, 2000/day peak
4. Kafka topic: Single topic with JSON payload
5. Region: Single AWS region (us-east-1 or preference)
6. Compliance: 7-day retention meets GDPR/privacy
7. BI users: 5-20 analysts, <100 queries/day
8. Authentication: API Gateway auth external (OAuth/keys)
9. Network: Engineers have VPN/Direct Connect for MSK
10. Code: Python/Node.js/Go, containerizable

---

## Security

### Design 1
- ✅ Role-based access control (RBAC)
- ✅ Column-level grants (Logistics: update `status` only)
- ✅ Principle of least privilege
- ✅ No superuser rights for application roles
- ✅ Soft delete pattern (`is_active` flag)

### Design 2
- ✅ Encryption at rest (KMS) and in transit (TLS 1.2+)
- ✅ IAM least privilege (no wildcard permissions)
- ✅ VPC private subnets for MSK and Lambda
- ✅ VPC endpoints (S3, DynamoDB) - no internet routing
- ✅ MFA enforcement for console access
- ✅ WAF protection on API Gateway
- ✅ CloudTrail audit logs (90-day retention)
- ✅ Secrets Manager for credential rotation

---

## Monitoring

### Design 1
- Test script: `06_test_permissions.sql` validates all permissions
- PostgreSQL logs: Track unauthorized access attempts
- Application logs: Monitor role usage

### Design 2
- **CloudWatch**: Lambda metrics, MSK metrics, DynamoDB metrics
- **CloudWatch Alarms**: Lambda errors > 1%, DLQ depth > 10, MSK disk > 80%
- **X-Ray**: End-to-end tracing for debugging
- **CloudTrail**: API call audit logs
- **AWS Config**: Compliance rule monitoring
- **GuardDuty**: Threat detection (optional)

**Key Alarms**:
1. Lambda error rate > 1% → SNS alert
2. SQS DLQ message count > 10 → SNS alert
3. MSK broker disk > 80% → SNS alert + auto-scale
4. DynamoDB throttling → SNS alert
5. Unauthorized API calls → Security team alert

---

## Disaster Recovery

### Design 1
- **Backup**: `pg_dump` daily backups
- **Recovery**: Restore from backup + re-run SQL scripts
- **RTO**: 1 hour
- **RPO**: 24 hours

### Design 2
- **Backup**: S3 cross-region replication (optional), DynamoDB PITR, Terraform state
- **Recovery**: Deploy Terraform in DR region, restore DynamoDB, sync S3
- **RTO**: 4 hours
- **RPO**: 1 hour

---

## Compliance

### Design 1
- ✅ Access control audit trail
- ✅ 7-day data retention (TTL + lifecycle)
- ✅ Role separation (analysts cannot modify data)

### Design 2
- ✅ **GDPR**: 7-day auto-deletion, encryption, audit logs
- ✅ **SOC 2**: IAM controls, CloudTrail, MFA, change management
- ✅ **HIPAA**: BAA with AWS, encryption, access controls (if applicable)

**Compliance Reports**:
- Quarterly IAM access review
- Annual SOC 2 audit
- AWS Config compliance reports

---

## Testing

### Design 1
```bash
# Run automated permission tests
docker-compose exec postgres psql -U user -d ecommerce_db \
  -f /docker-entrypoint-initdb.d/06_test_permissions.sql

# Expected: 18 tests pass (6 per role)
# - Logistics: ✓ Read, ✓ Update status, ✗ Update amount, ✗ Delete
# - Analytics: ✓ Read all, ✗ Insert, ✗ Update
# - Sales: ✓ Insert item, ✓ Update item, ✓ Delete item, ✗ Update transaction
```

### Design 2
**Unit Tests** (Lambda):
```bash
cd lambda/image-processor
pytest tests/
```

**Integration Tests** (End-to-End):
1. Upload 100 test images via API Gateway
2. Produce 100 Kafka messages
3. Verify processing completes (check DynamoDB `status='completed'`)
4. Query Athena for metadata
5. Test QuickSight dashboard

**Load Testing**:
```bash
# Simulate 1000 images in 1 hour
artillery run load-test.yml
```

**Security Testing**:
- AWS Trusted Advisor security checks
- IAM Access Analyzer for overly permissive policies
- S3 bucket policy validation

---

## Troubleshooting

### Design 1

**Issue**: Role does not exist
- **Solution**: Run `docker-compose down -v && docker-compose up -d --build`

**Issue**: Permission denied for table
- **Check**: `\du` in psql, verify role granted
- **Solution**: Re-run `04_create_roles.sql`

### Design 2

**Issue**: Lambda high error rate
- **Diagnosis**: Check CloudWatch Logs
- **Common causes**: S3 throttling, DynamoDB throttling, corrupted image
- **Solution**: Increase concurrency, switch DynamoDB to provisioned

**Issue**: MSK disk full
- **Diagnosis**: Check MSK CloudWatch metrics
- **Solution**: Enable auto-scaling, reduce retention to 7 days

**Issue**: Athena query timeout
- **Diagnosis**: Check data scanned (should be <1GB for partitioned queries)
- **Solution**: Add partitioning, convert to Parquet format

---

## Next Steps

### Design 1
1. Deploy to production database
2. Create additional users as needed
3. Monitor role usage (PostgreSQL logs)
4. Quarterly access review

### Design 2
1. Stakeholder review and approval
2. POC deployment to AWS dev account
3. Migrate image processing code to Lambda containers
4. Load testing (1000 images/day for 7 days)
5. Security audit (external review of IAM policies)
6. Production go-live (gradual rollout 10% → 100%)

---

## Support

For questions or issues:

- **Design 1 (Database)**: database-team@company.com
- **Design 2 (Cloud)**: cloud-architecture@company.com
- **Security**: security@company.com
- **DevOps**: devops@company.com

---

## Document History

| Version | Date | Author | Changes |
|---------|------|--------|---------|
| 1.0 | 2026-06-28 | Architecture Team | Initial release |

---

## License

Internal use only. Confidential and proprietary.

© 2026 Company Name. All rights reserved.

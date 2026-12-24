# PyFleet — Terraform AWS Infrastructure

## Overview

PyFleet is an AWS cloud infrastructure project built with Terraform. It demonstrates the design and provisioning of a modular, secure, and scalable cloud environment using AWS services and Infrastructure as Code (IaC).

The infrastructure is designed to support containerized application workloads running on EC2 instances in private subnets, with managed database services, controlled network access, traffic distribution, monitoring, and cost visibility.

The project focuses on:

- Modular infrastructure design using Terraform.
- Network isolation and controlled access across multiple Availability Zones.
- Highly available compute and database infrastructure.
- Blue-green application infrastructure.
- Layered security at the network, application, and edge levels.
- Centralized monitoring and alerting.
- Cloud resource and cost management.

---

## Infrastructure Architecture

PyFleet provisions an AWS environment in which public traffic reaches the application through CloudFront and the Application Load Balancer, while application instances and database resources remain in private subnets.

### High-Level Architecture

```text
                         +----------------------+
                         |        Users         |
                         +----------+-----------+
                                    |
                                    v
                         +----------------------+
                         |      CloudFront      |
                         |    Distribution      |
                         |    Viewer WAF        |
                         +----------+-----------+
                                    |
                                    v
                         +----------------------+
                         | Application Load     |
                         | Balancer (ALB)       |
                         | HTTPS Listener :443  |
                         | Origin WAF           |
                         +----------+-----------+
                                    |
                    +---------------+---------------+
                    |                               |
                    v                               v
           +------------------+           +------------------+
           | Blue Target Group|           | Green Target Group|
           +--------+---------+           +--------+---------+
                    |                               |
                    v                               v
           +------------------+           +------------------+
           | Blue Auto Scaling|           | Green Auto Scaling|
           | Group            |           | Group             |
           +--------+---------+           +--------+---------+
                    |                               |
                    +---------------+---------------+
                                    |
                                    v
                         +----------------------+
                         | Private Application  |
                         | Subnets              |
                         | EC2 / Docker         |
                         +----------+-----------+
                                    |
                                    v
                         +----------------------+
                         | PostgreSQL RDS       |
                         | Private DB Subnets   |
                         +----------------------+

              Supporting infrastructure:
              VPC | NAT Gateways | Bastion Hosts
              IAM | ECR | ACM | Route 53
              CloudWatch | SNS | AWS Budgets
```

The diagram represents the main application traffic path. Supporting infrastructure provides network connectivity, administrative access, identity management, monitoring, and cost visibility.

---

## 1. Network Infrastructure

The network module provisions the foundational AWS networking environment.

### VPC and Subnets

- VPC CIDR: `10.0.0.0/16`
- Two Availability Zones:
  - `us-east-1a`
  - `us-east-1b`
- Eight subnets distributed across the two Availability Zones:
  - Public ALB subnets.
  - Public bastion subnets.
  - Private application subnets.
  - Private database subnets.

### Routing and Connectivity

- Internet Gateway provides internet connectivity for public subnets.
- Public route table provides the default internet route.
- Two NAT Gateways provide outbound internet access for private resources.
- Each NAT Gateway is deployed in a different Availability Zone.
- Private application subnet routing uses the NAT Gateway in the corresponding Availability Zone.

This design separates publicly accessible infrastructure from application and database resources while providing controlled outbound connectivity.

---

## 2. Security Infrastructure

Security is implemented across multiple infrastructure layers.

### Security Groups

Security groups control communication between the major infrastructure components.

The design separates access for:

- Application Load Balancer.
- Application instances.
- Bastion hosts.
- Database resources.

Application and database communication is restricted through dedicated security group relationships rather than exposing database access publicly.

### AWS WAF

The infrastructure uses separate WAF protections for different traffic boundaries.

**CloudFront WAF**

Protects incoming viewer traffic with controls such as:

- Rate-based restrictions.
- Geographic restrictions.
- IP-based restrictions.

**ALB WAF**

Provides an additional origin-side security check using a custom origin header expected from CloudFront.

The ALB security group also restricts HTTPS ingress to the AWS-managed CloudFront origin-facing prefix list, with a separate IP-based rule available for testing.

Together, these controls provide layered protection between viewers, CloudFront, and the application origin.

---

## 3. Application Load Balancer

The ALB module provisions the Application Load Balancer and its supporting resources.

Components include:

- Application Load Balancer.
- Dedicated security group.
- Blue and green target groups.
- HTTPS listener on port `443`.
- Deployment listener on port `8080`.
- ACM certificate integration.
- S3 access logging.
- Health-check configuration.

### Traffic Management

The production HTTPS listener forwards traffic to the currently active target group.

The deployment listener allows the alternate target group to be associated with the ALB without immediately switching production traffic.

This provides the infrastructure foundation for blue-green deployment and health-check validation.

### Access Logging

ALB access logs are stored in an S3 bucket managed by the ALB module.

The module also manages the bucket policy required by the Elastic Load Balancing log-delivery service.

---

## 4. CloudFront

CloudFront provides the public-facing distribution layer in front of the ALB.

Its responsibilities include:

- Handling viewer requests.
- HTTPS enforcement.
- Forwarding application traffic to the ALB origin.
- Supporting edge-level WAF protection.
- CloudFront access logging through CloudWatch Logs.

The ALB remains the application origin, while CloudFront provides the external distribution layer.

The origin is additionally protected through network restrictions and the custom origin-header check.

---

## 5. ACM and DNS

The ACM module manages the certificate and DNS foundation required by the infrastructure.

It provisions:

- Route 53 hosted zone.
- Regional ACM certificate for the ALB.
- ACM certificate for CloudFront in `us-east-1`.
- DNS validation records.
- Certificate validation resources.

The CloudFront certificate must be provisioned in `us-east-1`, while the ALB certificate is provisioned in the ALB's AWS region.

The DNS automation module consumes the hosted zone and infrastructure outputs to manage the required application DNS records.

This separates certificate and hosted-zone ownership from the DNS records that point to the application infrastructure.

---

## 6. Compute and Auto Scaling

The ASG module provisions the EC2 application infrastructure.

### Launch Templates

Launch Templates define the EC2 instance configuration, including:

- AMI.
- Instance type.
- Security groups.
- IAM instance profile.
- Storage configuration.
- User data for application runtime initialization.

### Auto Scaling Groups

The infrastructure uses separate blue and green Auto Scaling Groups.

Both groups are designed to run application instances in private application subnets across the configured Availability Zones.

### Blue-Green Infrastructure

The blue-green model uses:

- Two Auto Scaling Groups.
- Two ALB target groups.
- A production HTTPS listener.
- A separate deployment listener.
- A health-check gate before production traffic is switched.

The deployment process allows a new application environment to be brought up and checked while the existing environment continues serving production traffic.

The production listener is updated only after the health-check process succeeds.

Terraform's dependency ordering supports this process, while the health-check script determines whether the gate succeeds or fails.

---

## 7. Bastion Infrastructure

The bastion module provisions controlled administrative access into the private network.

Two bastion instances are deployed across the public bastion subnets, one per Availability Zone.

They provide an entry point for:

- SSH access to private application instances.
- Administrative troubleshooting.
- SSH tunnelling to private database endpoints.

The bastion hosts provide an alternative administrative access path without requiring application instances or database resources to be publicly accessible.

---

## 8. Database Infrastructure

The database module provisions managed PostgreSQL infrastructure using Amazon RDS.

The database environment includes:

- PostgreSQL primary instance.
- Private DB subnet group.
- Database security group.
- Configurable storage and instance class.
- Encryption and backup configuration.
- Multi-AZ support.
- Read replica configuration.
- Database credentials managed through the configured secrets mechanism.

### Database Access

The database remains in private subnets and accepts application connections through the designated security group.

Administrative database access can be established through SSH tunnelling via the bastion infrastructure.

### Availability and Read Scaling

Multi-AZ deployment provides a standby database for availability and failover.

Read replicas provide additional read capacity and are separate from the Multi-AZ standby mechanism.

---

## 9. IAM and ECR

### IAM

The IAM module provisions the identity and permissions required by EC2 application instances.

It includes:

- EC2 IAM role.
- Instance profile.
- ECR read-only permissions.

EC2 instances use the attached instance profile to obtain temporary AWS credentials through the instance metadata service.

This avoids embedding long-lived AWS credentials into the application environment.

### ECR

The ECR module provisions the container image repository.

Its configuration includes:

- Repository creation.
- Image tag mutability settings.
- Lifecycle policy retaining the most recent ten images.
- Repository URL output.

The application instances use their IAM permissions to retrieve container images from ECR.

---

## 10. Monitoring and Alerting

The monitoring module provisions CloudWatch monitoring resources for the main infrastructure components.

### CloudWatch Metrics and Alarms

The monitoring configuration covers areas such as:

- ALB-generated 5XX errors.
- Target group unhealthy hosts.
- ALB response latency.
- Auto Scaling Group capacity.

These alarms provide visibility into application availability, traffic handling, and compute capacity.

### Dashboards

CloudWatch dashboards provide a consolidated view of the infrastructure's operational metrics, including the ALB, target groups, and Auto Scaling Groups.

### SNS Notifications

SNS topics distribute monitoring notifications to configured email subscriptions.

This provides an alerting path when monitored infrastructure metrics cross their configured thresholds.

---

## 11. Cost Monitoring

The cost monitoring module provisions AWS Budgets resources to provide visibility into infrastructure spending.

It includes:

- Daily cost budget.
- Actual cost notification threshold.
- Forecasted cost monitoring.
- SNS notification integration.

Configured notifications provide early visibility into unexpected cost increases.

AWS Budgets notifications are monitoring controls; they do not automatically stop resource consumption.

---

## Terraform Module Structure

The Terraform implementation is divided into reusable modules, each responsible for a specific infrastructure concern.

| Module | Responsibility |
|---|---|
| Network | VPC, subnets, gateways, and routing |
| Security | Security groups and network access controls |
| IAM | EC2 roles, instance profiles, and permissions |
| ECR | Container image repository and lifecycle policy |
| ACM | Certificates, hosted zone, and DNS validation |
| DNS Automation | Application DNS records |
| ALB | Load balancer, listeners, target groups, and access logs |
| CloudFront | Distribution and origin configuration |
| WAF | Web application firewall protections |
| ASG | Launch Templates and Auto Scaling Groups |
| Bastion | Administrative access to private resources |
| Database | PostgreSQL RDS infrastructure |
| Monitoring | CloudWatch dashboards, alarms, and SNS notifications |
| Monitoring Cost | AWS Budgets and cost notifications |

The modules are orchestrated through the root Terraform configuration in this directory.

---

## Configuration and Inputs

Infrastructure configuration is managed through Terraform variables and environment-specific variable files.

Configuration covers areas such as:

- AWS region and Availability Zones.
- VPC and subnet CIDR ranges.
- EC2 instance types and Auto Scaling capacities.
- Domain names and certificate configuration.
- Database engine and instance settings.
- Security and access configuration.
- Monitoring thresholds and notification settings.
- Resource tags.

Sensitive values should be supplied through an appropriate secrets-management mechanism rather than committed to version control.

---

## Outputs

The root Terraform configuration exposes outputs from the provisioned infrastructure where needed.

These include relevant identifiers and endpoints for:

- VPC and subnet resources.
- Security groups.
- NAT Gateways.
- IAM roles and instance profiles.
- ECR repository.
- ALB and target groups.
- Auto Scaling Groups.
- CloudFront distribution.
- ACM certificates.
- Route 53 hosted zone and DNS records.
- RDS database endpoints.
- CloudWatch dashboards and alarms.
- SNS topics.
- AWS Budgets.

Individual module outputs are defined within their respective module directories.

---

## Infrastructure Design Principles

**Modularity**

Each major infrastructure concern is separated into a Terraform module with defined inputs and outputs.

**Network Isolation**

Application and database workloads run in private subnets, with controlled ingress and egress paths.

**Layered Security**

Security groups, IAM permissions, WAF protections, and private networking provide multiple levels of access control.

**Availability**

Resources are distributed across Availability Zones, with redundant NAT Gateways, Auto Scaling Groups, and managed database availability options.

**Operational Visibility**

CloudWatch metrics, alarms, dashboards, and SNS notifications provide insight into infrastructure health.

**Cost Awareness**

AWS Budgets provide cost monitoring and notification mechanisms.

**Maintainability**

Infrastructure ownership is separated by module, making individual components easier to understand, manage, and evolve.

---

## Summary

PyFleet is a modular AWS infrastructure project that brings together networking, compute, managed databases, traffic distribution, security, monitoring, and cost management through Terraform.

The project demonstrates how individual AWS services can be organized into a coherent infrastructure architecture, with clear separation of responsibilities and controlled communication between components.

The emphasis is on understanding and managing the infrastructure as a system rather than provisioning isolated cloud resources.

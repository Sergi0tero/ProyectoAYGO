# Mixed Quality Architecture
# Some good practices, some bad ones

provider "aws" {
  region = "us-west-2"
}

# Good: VPC with proper CIDR
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true

  # Bad: Missing tags
}

# Good: Private subnet
resource "aws_subnet" "private_a" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "us-west-2a"
  map_public_ip_on_launch = false

  tags = {
    Name = "private-a"
  }
}

# Bad: Single AZ (no HA)
# Missing: private_b subnet

# Good: Public subnet
resource "aws_subnet" "public_a" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.100.0/24"
  availability_zone       = "us-west-2a"
  map_public_ip_on_launch = true

  tags = {
    Name        = "public-a"
    Environment = "production"
  }
}

# Good: Internet Gateway
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "main-igw"
  }
}

# Good: Security group with specific rules
resource "aws_security_group" "app" {
  name        = "app-sg"
  description = "Application security group"
  vpc_id      = aws_vpc.main.id

  # Good: Specific port
  ingress {
    description = "Application port"
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = [aws_vpc.main.cidr_block]
  }

  # Bad: Too permissive SSH
  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]  # Should be restricted
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "app-sg"
  }
}

# Good: S3 bucket with encryption
resource "aws_s3_bucket" "data" {
  bucket = "my-app-data-bucket"

  tags = {
    Name        = "data-bucket"
    Environment = "production"
  }
}

# Good: Encryption enabled
resource "aws_s3_bucket_server_side_encryption_configuration" "data" {
  bucket = aws_s3_bucket.data.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Bad: Missing versioning
# Bad: No public access block

# Mixed: EC2 instance
resource "aws_instance" "app" {
  ami           = "ami-0c55b159cbfafe1f0"
  instance_class = "t3.medium"
  subnet_id              = aws_subnet.private_a.id
  vpc_security_group_ids = [aws_security_group.app.id]

  # Good: Private subnet
  # Good: Uses security group
  
  # Bad: No IMDSv2
  # Bad: No monitoring
  # Bad: Root volume not encrypted
  
  root_block_device {
    volume_size = 30
    volume_type = "gp3"
    # Missing: encrypted = true
  }

  # Good: IAM instance profile
  iam_instance_profile = aws_iam_instance_profile.app.name

  tags = {
    Name        = "app-server"
    Environment = "production"
  }
}

# Good: IAM role for EC2
resource "aws_iam_role" "app" {
  name = "app-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name = "app-role"
  }
}

# Bad: Too permissive policy
resource "aws_iam_role_policy" "app" {
  name = "app-policy"
  role = aws_iam_role.app.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:*",  # Should be more specific
          "dynamodb:*"
        ]
        Resource = "*"  # Should be specific resources
      }
    ]
  })
}

resource "aws_iam_instance_profile" "app" {
  name = "app-profile"
  role = aws_iam_role.app.name
}

# Good: RDS with encryption
resource "aws_db_instance" "main" {
  identifier     = "app-db"
  engine         = "postgres"
  engine_version = "14.7"
  instance_class = "db.t3.small"

  allocated_storage = 50
  storage_encrypted = true  # Good
  storage_type      = "gp3"

  username = "dbadmin"
  password = var.db_password  # Good: using variable

  # Bad: Not Multi-AZ
  multi_az = false

  # Good: Not publicly accessible
  publicly_accessible = false

  # Good: Backup enabled
  backup_retention_period = 7

  skip_final_snapshot = false
  final_snapshot_identifier = "app-db-final"

  tags = {
    Name        = "app-database"
    Environment = "production"
  }
}

variable "db_password" {
  description = "Database password"
  type        = string
  sensitive   = true
  # Good: Sensitive variable
  # Bad: No validation
}

# Good: CloudWatch alarm
resource "aws_cloudwatch_metric_alarm" "high_cpu" {
  alarm_name          = "high-cpu-utilization"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = 120
  statistic           = "Average"
  threshold           = 80

  dimensions = {
    InstanceId = aws_instance.app.id
  }

  alarm_description = "Alert when CPU exceeds 80%"
  alarm_actions     = []  # Bad: No SNS topic configured
}

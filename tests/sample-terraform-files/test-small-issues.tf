# Architecture with minor issues
# Functional but could be improved

provider "aws" {
  region = "us-east-1"
}

# VPC without tags
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true
}

# Subnet in single AZ (no HA)
resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "us-east-1a"
  map_public_ip_on_launch = true

  tags = {
    Name = "public-subnet"
  }
}

# Security group with slightly permissive SSH
resource "aws_security_group" "web" {
  name        = "web-sg"
  description = "Web server security group"
  vpc_id      = aws_vpc.main.id

  # SSH from specific IP but could use bastion
  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["203.0.113.0/24"]
  }

  # HTTP instead of HTTPS
  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "web-sg"
  }
}

# S3 bucket without versioning
resource "aws_s3_bucket" "logs" {
  bucket = "application-logs-bucket"

  tags = {
    Name = "logs"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "logs" {
  bucket = aws_s3_bucket.logs.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# EC2 instance without IMDSv2
resource "aws_instance" "app" {
  ami                    = "ami-0c55b159cbfafe1f0"
  instance_type          = "t3.small"
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.web.id]

  # Missing metadata_options for IMDSv2
  # Missing monitoring
  # Missing detailed_monitoring

  root_block_device {
    volume_size = 20
    volume_type = "gp3"
    # Missing encryption
  }

  tags = {
    Name = "app-server"
  }
}

# RDS without Multi-AZ
resource "aws_db_instance" "database" {
  identifier           = "app-db"
  engine               = "postgres"
  engine_version       = "14.7"
  instance_class       = "db.t3.micro"
  allocated_storage    = 20
  storage_encrypted    = true
  username             = "dbadmin"
  password             = var.db_password
  skip_final_snapshot  = true
  publicly_accessible  = false
  multi_az             = false  # Should be true for HA

  tags = {
    Name = "app-database"
  }
}

variable "db_password" {
  description = "Database password"
  type        = string
  sensitive   = true
  # Good: using variable instead of hardcoding
  # But: no default, requires external input
}

# Missing backup configuration
# Missing CloudWatch alarms
# Missing lifecycle policies

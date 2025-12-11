# Moderately Bad Architecture
# Several security and architectural issues

provider "aws" {
  region = "eu-west-1"
}

# VPC without proper planning
resource "aws_vpc" "main" {
  cidr_block = "172.16.0.0/16"
}

# Single public subnet (no HA, no private subnets)
resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "172.16.1.0/24"
  availability_zone       = "eu-west-1a"
  map_public_ip_on_launch = true
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
}

# Overly permissive security groups
resource "aws_security_group" "default" {
  name   = "default-sg"
  vpc_id = aws_vpc.main.id

  # Way too open
  ingress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# S3 bucket without proper security
resource "aws_s3_bucket" "uploads" {
  bucket = "user-uploads"
  # Missing encryption
  # Missing versioning
  # Missing access logging
}

# EC2 with many issues
resource "aws_instance" "web" {
  ami                         = "ami-0c55b159cbfafe1f0"
  instance_type               = "t2.small"
  subnet_id                   = aws_subnet.public.id
  vpc_security_group_ids      = [aws_security_group.default.id]
  associate_public_ip_address = true

  # Hardcoded credentials in user data
  user_data = <<-EOF
              #!/bin/bash
              export API_KEY="12345-abcde-67890-fghij"
              export DB_HOST="database.internal"
              export DB_USER="admin"
              export DB_PASS="MyPassword123"
              
              apt-get update
              apt-get install -y nginx
              
              # Insecure: downloading from HTTP
              wget http://example.com/app.tar.gz
              tar -xzf app.tar.gz
              EOF

  # No encryption on root volume
  root_block_device {
    volume_size           = 20
    delete_on_termination = true
  }

  # No monitoring, no IMDSv2
}

# RDS with security issues
resource "aws_db_instance" "main" {
  identifier        = "webapp-db"
  engine            = "mysql"
  engine_version    = "5.7"  # Old version
  instance_class    = "db.t2.micro"
  allocated_storage = 20

  username = "root"
  password = "Password123!"  # Hardcoded!

  # Public access enabled
  publicly_accessible = true

  # No encryption
  storage_encrypted = false

  # No backups
  backup_retention_period = 0

  # Skip snapshot on deletion
  skip_final_snapshot = true

  vpc_security_group_ids = [aws_security_group.default.id]
}

# ElastiCache without encryption
resource "aws_elasticache_cluster" "cache" {
  cluster_id           = "app-cache"
  engine               = "redis"
  node_type            = "cache.t2.micro"
  num_cache_nodes      = 1
  parameter_group_name = "default.redis7"
  port                 = 6379
  security_group_ids   = [aws_security_group.default.id]

  # No encryption in transit
  # No encryption at rest
}

# IAM user with admin access
resource "aws_iam_user" "developer" {
  name = "dev-user"
}

resource "aws_iam_user_policy_attachment" "developer_admin" {
  user       = aws_iam_user.developer.name
  policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"
}

resource "aws_iam_access_key" "developer" {
  user = aws_iam_user.developer.name
}

# Outputs that expose sensitive data
output "db_password" {
  value = aws_db_instance.main.password
  # Should be marked sensitive
}

output "access_key" {
  value = aws_iam_access_key.developer.id
}

output "secret_key" {
  value = aws_iam_access_key.developer.secret
  # Exposing secrets in output!
}

# Missing:
# - Tags on most resources
# - CloudWatch monitoring
# - VPC Flow Logs
# - Proper network segmentation
# - Secrets management
# - Auto Scaling
# - Load balancing
# - Multi-AZ deployment

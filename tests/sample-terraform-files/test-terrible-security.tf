# TERRIBLE EXAMPLE - Multiple security violations
# DO NOT USE IN PRODUCTION

provider "aws" {
  region     = "us-east-1"
  access_key = "AKIAIOSFODNN7EXAMPLE"
  secret_key = "wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY"
}

# Security group completely open
resource "aws_security_group" "open_to_world" {
  name = "wide-open-sg"

  ingress {
    from_port   = 0
    to_port     = 65535
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 0
    to_port     = 65535
    protocol    = "udp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# Public S3 bucket without encryption
resource "aws_s3_bucket" "public_data" {
  bucket = "my-totally-public-bucket"
  acl    = "public-read"
}

# EC2 instance with hardcoded password
resource "aws_instance" "web" {
  ami                         = "ami-12345678"
  instance_type               = "t2.micro"
  associate_public_ip_address = true
  vpc_security_group_ids      = [aws_security_group.open_to_world.id]

  user_data = <<-EOF
              #!/bin/bash
              export DB_PASSWORD="SuperSecret123!"
              export API_KEY="sk-1234567890abcdefghijklmnop"
              echo "admin:password123" > /etc/admin-creds
              mysql -u root -pMyPassword123 mydb
              EOF
}

# RDS without encryption, publicly accessible
resource "aws_db_instance" "database" {
  identifier             = "mydb"
  engine                 = "mysql"
  instance_class         = "db.t2.micro"
  allocated_storage      = 20
  username               = "admin"
  password               = "password123"
  publicly_accessible    = true
  skip_final_snapshot    = true
  storage_encrypted      = false
  backup_retention_period = 0
}

# IAM user with hardcoded credentials
resource "aws_iam_user" "developer" {
  name = "dev-user"
}

resource "aws_iam_access_key" "developer_key" {
  user = aws_iam_user.developer.name
}

resource "aws_iam_user_policy" "developer_policy" {
  name = "dev-policy"
  user = aws_iam_user.developer.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action   = "*"
        Effect   = "Allow"
        Resource = "*"
      }
    ]
  })
}

# Lambda with admin permissions
resource "aws_lambda_function" "insecure" {
  filename      = "function.zip"
  function_name = "insecure-lambda"
  role          = aws_iam_role.lambda_admin.arn
  handler       = "index.handler"
  runtime       = "python3.9"

  environment {
    variables = {
      SECRET_KEY = "my-secret-key-1234567890"
      API_TOKEN  = "ghp_abcdefghijklmnopqrstuvwxyz123456"
    }
  }
}

resource "aws_iam_role" "lambda_admin" {
  name = "lambda-admin-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "lambda_admin_attach" {
  role       = aws_iam_role.lambda_admin.name
  policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"
}

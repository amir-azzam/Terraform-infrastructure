# AWS Region (us-east-1)
# │
# └── VPC: vpc-1 (10.0.0.0/16)
#     │
#     ├── Subnets
#     │   ├── public-subnet  (10.0.1.0/24) [map_public_ip_on_launch = true]
#     │   └── private-subnet (10.0.2.0/24)
#     │
#     ├── Internet Gateway: IGW
#     │   └── attached to vpc-1
#     │
#     ├── Elastic IP: nat-eip
#     │   └── attached to NAT Gateway
#     │
#     ├── NAT Gateway: nat-gw
#     │   ├── lives in → public-subnet
#     │   ├── uses     → nat-eip
#     │   └── depends  → IGW (must exist first)
#     │
#     ├── Route Tables
#     │   ├── rt-public
#     │   │   ├── rule: 0.0.0.0/0 → IGW
#     │   │   └── associated to → public-subnet
#     │   │
#     │   └── rt-private
#     │       ├── rule: 0.0.0.0/0 → nat-gw
#     │       └── associated to → private-subnet
#     │
#     └── Traffic Flow
#         │
#         ├── public-subnet EC2
#         │   └── internet traffic → rt-public → IGW → internet
#         │
#         └── private-subnet EC2
#             └── internet traffic → rt-private → nat-gw → IGW → internet
#                                                 (one-way only, no inbound)

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

# Create a VPC
resource "aws_vpc" "vpc-1" {
  cidr_block = "10.0.0.0/16"
  tags = {
    Name = "vpc-1"
  }
}

# Create public and private subnets
resource "aws_subnet" "public-subnet" {
  vpc_id     = aws_vpc.vpc-1.id
  cidr_block = "10.0.1.0/24"
  map_public_ip_on_launch = true

  tags = {
    Name = "public-Subnet"
  }
}
resource "aws_subnet" "private-subnet" {
  vpc_id     = aws_vpc.vpc-1.id
  cidr_block = "10.0.2.0/24"

  tags = {
    Name = "private-Subnet"
  }
}   


# Create an Internet Gateway and associate it with the VPC
resource "aws_internet_gateway" "IGW" {
  vpc_id = aws_vpc.vpc-1.id

  tags = {
    Name = "gw-for-public-rt"
  }

}
# Create a route table for the public subnet
resource "aws_route_table" "rt-public" {
  vpc_id = aws_vpc.vpc-1.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.IGW.id
  }

  tags = {
    Name = "rt-public"
  }
}

# Associate the public subnet with the route table
resource "aws_route_table_association" "asso-public-subnet" {
  subnet_id      = aws_subnet.public-subnet.id
  route_table_id = aws_route_table.rt-public.id

}

#private rt
resource "aws_route_table" "rt-private" {
  vpc_id = aws_vpc.vpc-1.id
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat-gw.id   # not gateway_id — nat_gateway_id
  }
  tags = { Name = "rt-private" }
}

# Create a NAT Gateway in the public subnet
resource "aws_nat_gateway" "nat-gw" {
  allocation_id = aws_eip.nat-eip.id
  subnet_id     = aws_subnet.public-subnet.id

  tags = {
    Name = "nat-gw"
  }

  # To ensure proper ordering, it is recommended to add an explicit dependency
  # on the Internet Gateway for the VPC.
  depends_on = [aws_internet_gateway.IGW]
}

# Create an Elastic IP for the NAT Gateway
resource "aws_eip" "nat-eip" {
  domain     = "vpc"
  depends_on = [aws_internet_gateway.IGW]
}

# Associate the private subnet with the route table
resource "aws_route_table_association" "asso-private-subnet" {
  subnet_id      = aws_subnet.private-subnet.id
  route_table_id = aws_route_table.rt-private.id

}
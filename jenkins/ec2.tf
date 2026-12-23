# The Jenkins server: one EC2 instance in the cluster VPC's public subnet, with a fixed public
# address, so the Jenkins URL and the GitHub webhook never change.

resource "aws_instance" "jenkins" {
  # insecure_value only means "shown in plan output"; an AMI ID is public information.
  ami                    = data.aws_ssm_parameter.al2023_ami.insecure_value
  instance_type          = var.instance_type
  subnet_id              = data.aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.jenkins.id]
  iam_instance_profile   = aws_iam_instance_profile.jenkins.name

  # This VPC's public subnets don't hand out public IPs on their own. Without one at launch, the
  # first-boot install could start before the Elastic IP is attached and find no internet.
  associate_public_ip_address = true

  user_data = templatefile("${path.module}/user_data.sh.tftpl", {
    jenkins_port    = var.jenkins_port
    kubectl_version = var.kubectl_version
    kubectl_sha256  = var.kubectl_sha256
    helm_version    = var.helm_version
    helm_sha256     = var.helm_sha256
  })

  root_block_device {
    volume_size = var.root_volume_gb
    volume_type = "gp3"
    encrypted   = true
  }

  metadata_options {
    http_tokens = "required" # IMDSv2 only
  }

  lifecycle {
    # ami: a newer Amazon Linux image must not replace the server and wipe its Jenkins setup.
    # user_data: runs once at first boot; editing it later would only restart the instance.
    ignore_changes = [ami, user_data]
  }

  tags = { Name = "${var.project_name}-jenkins" }
}

resource "aws_eip" "jenkins" {
  domain = "vpc"

  tags = { Name = "${var.project_name}-jenkins" }
}

resource "aws_eip_association" "jenkins" {
  instance_id   = aws_instance.jenkins.id
  allocation_id = aws_eip.jenkins.id
}

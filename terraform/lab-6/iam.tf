# Labs 1 and 2b: what the app servers may do. Lambda has a smaller role of its own, in lambda.tf.

resource "aws_iam_role" "server" {
  count = local.has_servers ? 1 : 0

  name        = "shortener-server"
  description = "App servers of the URL shortener"

  # Who may use this role: EC2 servers.
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "server" {
  for_each = local.has_servers ? toset([
    "AmazonSSMManagedInstanceCore",       # terminal sessions
    "CloudWatchAgentServerPolicy",        # logs
    "AmazonEC2ContainerRegistryPullOnly", # download the image
  ]) : toset([])

  role       = aws_iam_role.server[0].name
  policy_arn = "arn:aws:iam::aws:policy/${each.key}"
}

# The wrapper that lets a server carry the role. The console makes it for you without saying so.
resource "aws_iam_instance_profile" "server" {
  count = local.has_servers ? 1 : 0

  name = "shortener-server"
  role = aws_iam_role.server[0].name
}

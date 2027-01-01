# Labs 1 and 2b: what the app servers may do. Nothing here can change the image or other secrets.

resource "aws_iam_role" "server" {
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
  for_each = toset([
    "AmazonSSMManagedInstanceCore",       # terminal sessions
    "CloudWatchAgentServerPolicy",        # logs
    "AmazonEC2ContainerRegistryPullOnly", # download the image
  ])

  role       = aws_iam_role.server.name
  policy_arn = "arn:aws:iam::aws:policy/${each.key}"
}

# Read the database password, and no other secret. DynamoDB needs no password: see use_links_table in dynamodb.tf.
resource "aws_iam_role_policy" "read_database_secret" {
  count = local.has_postgres ? 1 : 0

  name = "read-database-secret"
  role = aws_iam_role.server.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = "secretsmanager:GetSecretValue"
      Resource = aws_db_instance.main[0].master_user_secret[0].secret_arn
    }]
  })
}

# The wrapper that lets a server carry the role. The console makes it for you without saying so.
resource "aws_iam_instance_profile" "server" {
  name = "shortener-server"
  role = aws_iam_role.server.name
}

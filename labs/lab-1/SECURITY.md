# Lab 1: Security notes

**In one sentence:** only web traffic can reach the server, the server holds no AWS keys, and administrators sign in through IAM instead of SSH.

## How each part is protected

| Area | Control | What it protects against |
|---|---|---|
| Network access | Security group allows only ports 80 and 443 in | Scans and attacks on any other port |
| Administrator access | Session Manager. No SSH key and no rule for port 22 | Stolen keys and password guessing |
| AWS permissions | IAM role with temporary credentials | Access keys leaking from the server |
| Instance credentials | IMDSv2 required, so every request needs a session token | Simple attacks that trick an app into reading the role's credentials |
| Data in transit | HTTPS from the browser to Caddy. HTTP is redirected | Eavesdropping and tampering |
| Data on disk | EBS encryption by default, turned on before class | Someone reading a copied disk or snapshot |
| Database | Postgres has no published port. Only containers on the same Docker network reach it | Direct database attacks |
| Database password | Generated on the server and readable only by root | Shared or guessable passwords |
| App | Runs as an ordinary user inside its container | Limits the damage if the app is broken into |
| Backups | Snapshots of an encrypted disk are encrypted too, and private to your account | Someone copying your data from a backup |
| Creating links | Class key, checked by the app | Strangers using your site for phishing links |

## Permissions the server has

| Policy | Allows |
|---|---|
| `AmazonSSMManagedInstanceCore` | Session Manager and other Systems Manager features |
| `CloudWatchAgentServerPolicy` | Creating log groups and streams, writing logs, and sending metrics |

These AWS-managed policies are convenient, but broader than we need. A production role would name the exact log group.

Data Lifecycle Manager has its own role, so your server needs no permission to make or delete backups. That matters: someone who breaks into the server can't use its role to delete your snapshots.

## A backup is a copy of your secrets

A snapshot holds everything on the disk: every link, the database password and the class key. Protect it like the server itself.

- Never make a snapshot public. People search public snapshots for passwords.
- Anyone in your account who can create a volume from a snapshot can read all of it.
- Attackers often go for the backups first. Companies keep a second copy in a separate account for this reason.

## A copy in another Region needs the same protection

The recovery image in session 1d holds everything: links, database password, class key and certificate. It now exists in two Regions, so there are two places to protect and two to clean up. Encryption keys belong to one Region too, so AWS encrypts the copy with a key from the new Region.

## An image must hold no secrets

A secret in an AMI is copied to every server started from it, and to everyone the AMI is shared with. You also can't change it there. You must make a new image.

- For a template that you will reuse, bake a clean temporary server, never one that has been in use. `deploy/bake.sh` checks for settings, data and access keys.
- Add secrets when a server **starts**, not when the image is made. In lab 2 they come from Secrets Manager.
- Never make an AMI public unless you mean to.
- An old image has old security holes. Rebuild it regularly.

## Monitoring is a security tool too

A sudden rise in CPU with no more visitors can mean that someone is running their own program on your server. Alarms can also cause harm: anyone who can edit an alarm can make it stop or terminate the server.

## Who did what

- **AWS CloudTrail** records most management actions in your account, including who started a Session Manager session. Its event history keeps 90 days without any setup.
- CloudTrail does not record the commands typed in a session. Session Manager can save those separately if you turn that on.
- The app's log shows Caddy's address for every request, not the visitor's.

## Who is knocking?

Bots scan the whole internet for known weaknesses, all day. New HTTPS certificates are listed publicly, so a new site is found within minutes. Our own test server had more than 500 log lines in its first ten minutes, and many were not from us.

| Paths containing | What the bot hopes to find |
|---|---|
| `.env`, `.git` | Passwords or source code left on the server by mistake |
| `wp-login`, `wp-admin` | A WordPress site with a weak password |
| `vite`, `@id`, `node_modules` | A development tool left open to the internet |

Our app has none of these, so it answers `404`.

The security group can't stop these requests. They arrive on port 443, just like any visitor. It works with **addresses and ports**, not with what a request asks for. Filtering by content is the job of WAF, in lab 4.

You will look at your own visitors in the exercise "Who's visiting your server?" in the lab 1 guide.

## Known gaps

| Gap | Why we accept it here | Where it improves |
|---|---|---|
| Everyone shares one class key | Simple for a first lab | Lab 4, with Cognito |
| No limit on how fast someone can send requests | Low traffic | Lab 4, with WAF |
| App and database share one server | The point of the lab is to see this | Lab 2 |
| Passwords are stored in a file on the server | Only root can read it | Lab 2, with Secrets Manager |
| The server can connect out to anywhere | It must download software | A production system would restrict this |
| Containers can reach the role's credentials | The hop limit is 2 so the app can read its instance ID | Keep the role's permissions small |

## Try it

1. On the server, run `aws sts get-caller-identity`. Which identity is it using, and where did the credentials come from?
2. Run `sudo ss -tln`. SSH is probably listening on port 22. Why can't anyone on the internet reach it?
3. In EC2, open your snapshot and find **Encryption**. Then look at its permissions. Who can use it?
4. In CloudTrail's event history, find the `StartSession` event you created.

# Lab 1: Well-Architected notes

The [AWS Well-Architected Framework](https://docs.aws.amazon.com/wellarchitected/latest/framework/welcome.html) looks at a design from six sides, called **pillars**. Here is how this lab's design rates if it had to run as a small public service, not only as a class exercise.

> These ratings are **our own judgement, for learning**. AWS does not give scores like these. See [how the ratings work](../WELL-ARCHITECTED.md).

## Ratings

| Pillar | Rating |
|---|---|
| Operational excellence | **Fair** |
| Security | **Fair** |
| Reliability | **Weak** |
| Performance efficiency | **Weak** |
| Cost optimization | **Good** |
| Sustainability | **Fair** |

## Why, and what to do next

### Operational excellence: Fair

Logs, metrics and alarms tell you when something is wrong, and one alarm can reboot a stuck server. The setup script can be repeated, and an AMI makes new servers identical. But the AWS parts are built by hand, and nothing notices if only the app fails.

**Next step:** Check the app itself, not only the server (lab 2). Describe the setup in CloudFormation or Terraform.

### Security: Fair

Good basics: no SSH, a role instead of keys, HTTPS, encrypted disk. But everyone shares one key, and there are no request limits.

**Next step:** Use individual sign-ins (lab 4) and move the password to Secrets Manager (lab 2).

### Reliability: Weak

One server in one zone holds the app **and** the data. If either is lost, the site is down. Daily snapshots limit the damage, and you have practised a restore. An AMI replaces the server quickly, but not its data. You have practised recovering in another Region, but it is slow and manual. A restore is done by hand, and you can lose up to a day of links.

**Next step:** Separate the data from the server, and run more than one server (lab 2).

### Performance efficiency: Weak

It is fast enough for a class, but the only way to grow is a bigger server, with downtime to change it.

**Next step:** Spread the load across several servers (lab 2).

### Cost optimization: Good

About $13 a month, and it can be stopped. For a small site, little is wasted. Still, you pay for the server while nobody visits.

**Next step:** Stop it when idle. Check whether the server is the right size.

### Sustainability: Fair

One small server is modest, but it runs all day for very few requests.

**Next step:** Stop it when idle, or test an ARM (Graviton) server.

## The main trade-off

This design chooses **low cost and simplicity** over **reliability**. That is the right choice for a personal project or a first lab. It is the wrong choice for a business that loses money when the site is down.

The framework does not ask for top marks everywhere. It asks you to **know which risks you are taking, and why**.

## Questions

1. Which rating do you disagree with? Give a reason from the design.
2. You may improve only **one** pillar before launch. Which one, and what would you change?
3. What would make "Weak" for reliability acceptable?

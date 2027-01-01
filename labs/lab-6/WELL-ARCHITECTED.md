# Lab 6: Well-Architected notes

The [AWS Well-Architected Framework](https://docs.aws.amazon.com/wellarchitected/latest/framework/welcome.html) looks at a design from six sides, called **pillars**. Here is how this lab's design rates if it had to run as a small public service, not only as a class exercise.

> These ratings are **our own judgment, for learning**. AWS does not give scores like these. See [how the ratings work](../WELL-ARCHITECTED.md).

## Ratings

| Pillar | Rating | Lab 5 |
|---|---|---|
| Operational excellence | **Good** | Good |
| Security | **Good** | Good |
| Reliability | **Good** | Good |
| Performance efficiency | **Good** | Strong |
| Cost optimization | **Strong** | Good |
| Sustainability | **Strong** | Good |

## Why, and what to do next

### Operational excellence: Good

There is very little left to run: 37 parts in Terraform, where lab 5 had 75. Every version of the function is kept, so going back is quick. But when something is wrong, you can't log in and look.

**Next step:** Turn on tracing with AWS X-Ray, to follow one visit through all the services.

### Security: Good

There is no operating system to update, and the role is the smallest of the whole course. The second door is the weak point, and you close it in lab 6b.

**Next step:** Scan the image for known problems.

### Reliability: Good

Lambda, API Gateway and DynamoDB all use several zones by themselves, and the single NAT Gateway is gone. But your account's limit for copies is a hard wall: visitors above it are refused.

**Next step:** Ask AWS for a higher limit before a busy day, not during it.

### Performance efficiency: Good

Most visitors are served quickly, and a rush needs no preparation. But the first visitor after a quiet time waits for the app to start: about 2 seconds in our test. The others waited 36 ms, where the servers of lab 5 took 10 ms. Lab 5 has no slow first visitor.

**Next step:** Make the app start with less work, or pay to keep some copies warm. More memory hardly helped in our test.

### Cost optimization: Strong

About $8 a month with no visitors, and a few dollars for each million visits.

**Next step:** Compare with servers again when you pass 53 million visits a month.

### Sustainability: Strong

The app uses a computer only while somebody waits for an answer.

**Next step:** Lambda also runs on Arm processors, which use less energy. Your image must be built for them.

## The main trade-off

This design gives up **control** for **simplicity and a bill that follows the visitors**. You can't choose the server, log in to it or keep it warm for free. And it is tied to AWS more than any other lab. The app itself can still run anywhere, because it is a normal web app in a container.

## Questions

1. Lab 6 is rated lower than lab 5 for performance. For which kind of site would that not matter at all?
2. Which pillar would change most if your site had steady traffic, day and night?
3. Write your own ratings for all six labs, and compare them with a classmate's.

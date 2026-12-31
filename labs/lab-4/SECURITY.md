# Lab 4: Security notes

**In one sentence:** the public edge moves to CloudFront, WAF filters requests there, and people sign in as themselves.

## What improved since lab 3

| Lab 3 | Lab 4 |
|---|---|
| The load balancer has a public address | It is private. CloudFront is the only way in |
| No filtering of web requests | WAF rules and request limits |
| One shared class key | A Cognito account for each person |
| App servers send the web page | S3 sends it from a private bucket |

## Layers a request passes

| Layer | Question it answers |
|---|---|
| WAF, on CloudFront | Does this request look like an attack, or come too often? |
| CloudFront | Is it HTTPS? Where should this path go? |
| Load balancer security group | Did it come through CloudFront? |
| Load balancer rule on `/api/*` | Is there a valid token? |
| App | Is the address a real `http` or `https` link? |

No single layer is enough. This approach is called **defense in depth**.

## Settings that matter

| Service | Setting | Why |
|---|---|---|
| CloudFront | Redirect HTTP to HTTPS | No unencrypted visits |
| WAF | Three AWS managed rule groups, plus a limit of 1,000 visits a minute from one address | Common attacks and floods |
| S3 | Block all public access, and allow only this distribution through **origin access control** | Nobody can go around CloudFront |
| Cognito | **Turn off self-registration**, and invite each person | Otherwise anyone on the internet can make an account and create links |
| Cognito app client | No client secret, authorization code flow with PKCE | A web page can't keep a secret. PKCE protects the sign-in without one |
| Load balancer | Check the token on `/api/*`, including the `client_id` claim | Accept only tokens issued for this app |
| App | `AUTH_MODE=alb` | The app **trusts** the load balancer, so nothing else may reach port 8000 |

## Security group chain

| Group | Accepts | From |
|---|---|---|
| `shortener-alb` | 443 | The security group that CloudFront creates for VPC origins |
| `shortener-app` | 8000 | `shortener-alb` |
| `shortener-db` | 5432 | `shortener-app` |
| `shortener-cache` | 6379 | `shortener-app` |

## How token checking works

Cognito signs each token with a private key that only Cognito has. The load balancer uses the matching **public** key to check the signature, the issuer and the expiry time. A changed or expired token fails.

![The browser gets a token from Cognito and sends it with each request. The load balancer checks the signature with Cognito's public keys, and passes only good tokens to the app.](sign-in.png)

The load balancer does not ask Cognito whether the user is still allowed. **After sign-out, a token that someone copied still works until it expires.** The same is true for a person whose account you disable. Keep access tokens short-lived.

![Ada's account is disabled at 10:03. A new sign-in is refused at once, but her old token works until 10:10, when it ends.](token-life.png)

## Who created a link?

The app writes a line in its log for each new link, such as `created code=aB3xK9p by=84a8e4c8-...`. The number is the person's name in Cognito. With a class key, the line can only say `by=class-key`.

## Known gaps

| Gap | What production would do |
|---|---|
| Any signed-in person can see click counts for any link | The log knows who created it. Save that with the link, and check it |
| People sign in with a password only | Ask for a second factor (MFA), or use passkeys |
| The web page keeps the token in browser storage, where a script injected into the page could read it | Add a content security policy, or keep tokens on the server side |
| The database version stays the same until somebody changes it in the code. We do this so that the move to Aurora works | Let AWS install small updates by itself, because they repair security problems |
| Short links can point to harmful sites | Check addresses against a list of known bad sites |
| WAF can refuse real visitors, such as a big office that shares one address | Watch new rules in **count** mode first, and check what they would have blocked |
| CloudFront, WAF and load balancer logs are not kept by default | Turn them on, and look at them |

## Try it

1. Send a request to `/api/links` with no token, then with one letter of a real token changed. Which layer refuses each one?
2. Try to open the web page's file directly from S3. What happens?
3. Why is a short link allowed without a token, and what protects that path instead?
4. Try to shorten `http://10.0.0.1/report`. Who refuses it, WAF or the app? Is that right?

Question 1 needs lab 4b. You can try the others after lab 4a.

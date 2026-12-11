> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Demo

`https://demo.groupifico.com` serves the development sample data from a production build, so people can sign in as a sample member and try the app. It runs beside production on the same server as the `demo` Kamal destination, `config/deploy.demo.yml`, with its own container, image, storage volume and credentials, and it never reaches production's data or its backup.

What makes it a demo is the `demo` Rails environment, `config/environments/demo.rb`, which requires production's and changes only this:

- **Its host** is `demo.groupifico.com`, for requests and for the links in its emails.
- **Its emails are caught**, never sent: Mailbin keeps them under `storage/mailbin` on demo's volume and shows them at `/mailbin`, and `SampleAddressesInterceptor` drops every recipient outside `example.com`, so that public page only ever shows sample addresses.
- **It files no feedback** as issues.
- **It tells search engines not to index it**, through an `X-Robots-Tag` header on every response, and every page shows a banner saying it is a demo.

Its credentials hold a `secret_key_base` and nothing else. Their key, `config/credentials/demo.key`, is never committed: it lives in the password manager, and `.kamal/secrets.demo` reads it from the checkout that deploys, so copy it to the same path in that checkout first.

Every command below runs from the repository root, in a shell where `KAMAL_SERVER` is set, as for any `bin/kamal` command.

## Deploying

The first deploy needs the DNS records for `demo.groupifico.com` in place, or the certificate is not issued, and starts with setup:

```sh
bin/kamal setup -d demo
```

Every later deploy is:

```sh
bin/kamal deploy -d demo
```

The first boot creates the databases and seeds the sample data before Puma answers, which is why the destination gives it `deploy_timeout: 120`. Should a first boot still come up with no groups, reseed it as below.

## Reseeding

A reseed replaces every record with the sample data and empties the caught mail, undoing whatever visitors changed. Put demo in maintenance first, so no visitor writes between the truncate and the seed, which would leave a database the seeds skip:

```sh
bin/kamal app maintenance -d demo
bin/kamal reseed -d demo
bin/kamal app live -d demo
```

`reseed` is an alias for `bin/rails demo:reseed` inside demo's container. Solid Queue's processes, which run inside Puma, notice their rows are gone at their next heartbeat, within a minute, and are replaced, so mail keeps flowing without a restart. Running the reseed on a schedule is #665.

## Reading its mail

Open `https://demo.groupifico.com/mailbin`. Anyone can, and anyone can clear it, since everything there is sample data.

## Stopping and starting

```sh
bin/kamal app stop -d demo
bin/kamal app start -d demo
```

A stopped demo keeps its volume, so it starts again with the data it had.

## Checking it

`bin/kamal app details -d demo` shows whether its container is running, and `bin/kamal logs -d demo` follows its log. It shares the server with production, so `docker stats` on the server shows what it costs.

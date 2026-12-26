// Bowtie's private client entry points. Only typed Paneru requests cross the Mach port.
async fn bowtie(args: &[&str]) -> Result<()> {
    use crate::types::commands::{Command, Operation};
    use crate::types::windowset::LayoutOp;
    use crate::types::wire::OpOutcome;
    let fail = |s: &str| Error::Generic(s.to_owned());
    match args {
        ["validate", input] => {
            let _ = crate::config::Config::try_from(*input)?;
        }
        ["snapshot"] => {
            let result: Response = connect()?.call(&Request::WindowSet).await?;
            let Response::WindowSet(set) = result else {
                return Err(unexpected(&result));
            };
            println!(
                "{}",
                serde_json::to_string(&set).map_err(|e| fail(&e.to_string()))?
            );
        }
        ["apply" | "check", json] => {
            let ops: Vec<LayoutOp> =
                serde_json::from_str(json).map_err(|e| fail(&e.to_string()))?;
            if args[0] == "check" {
                return Ok(());
            }
            let result: Response = connect()?.call(&Request::Apply(ops)).await?;
            let Response::Applied(results) = result else {
                return Err(unexpected(&result));
            };
            for outcome in results {
                if let OpOutcome::Refused(message) = outcome {
                    return Err(fail(&message));
                }
            }
        }
        ["width", ratio] => {
            let ratio = ratio.parse::<f64>().map_err(|_| fail("Invalid width"))?;
            if !(0.1..=1.0).contains(&ratio) {
                return Err(fail("Width outside range"));
            }
            connect()?
                .send(&Request::Command(Command::Window(Operation::SetWidth(
                    ratio,
                ))))
                .await?;
        }
        ["verify", rest @ ..] => {
            crate::types::argv::parse_command(rest)?;
        }
        _ => return Err(fail("Unknown Bowtie command")),
    }
    Ok(())
}

// Bowtie keeps one client alive instead of paying the cost of process
// startup for every keystroke and dashboard refresh. EOF follows app exit.
fn serve_bowtie() -> Result<()> {
    use std::io::{BufRead, Write};
    let mut writer = std::io::stdout().lock();
    for line in std::io::stdin()
        .lock()
        .lines()
        .map_while(std::result::Result::ok)
    {
        let reply = futures_lite::future::block_on(async {
            let args: Vec<String> =
                serde_json::from_str(&line).map_err(|err| Error::Generic(err.to_string()))?;
            let parts: Vec<_> = args.iter().map(String::as_str).collect();
            match parts.as_slice() {
                ["bowtie", "snapshot"] => {
                    let response: Response = connect()?.call(&Request::WindowSet).await?;
                    let Response::WindowSet(set) = response else {
                        return Err(unexpected(&response));
                    };
                    serde_json::to_value(&set).map_err(|err| Error::Generic(err.to_string()))
                }
                ["overview"] | ["window", ..] | ["bowtie", "apply" | "width", _] => {
                    send_command(args).await?;
                    Ok(serde_json::json!({"ok":true}))
                }
                _ => Err(Error::Generic("Invalid Bowtie action".into())),
            }
        });
        let value = reply.unwrap_or_else(|err| serde_json::json!({"error":err.to_string()}));
        if writeln!(writer, "{value}")
            .and_then(|()| writer.flush())
            .is_err()
        {
            break;
        }
    }
    Ok(())
}

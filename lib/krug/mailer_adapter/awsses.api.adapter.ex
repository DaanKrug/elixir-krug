defmodule Krug.AwsSesApiAdapter do

  @moduledoc false

  alias Krug.MimeBuilder
  
  require Logger
  @behaviour Bamboo.Adapter


  def handle_config(config) do
    config
  end

  def supports_attachments?() do
    false
  end

  def deliver(email,config) do 
    aws_config = [
      access_key_id: config[:username],
      secret_access_key: config[:password],
      region: config[:server] 
                |> extract_region()
    ]
    email
      |> MimeBuilder.encode()
      |> ExAws.SES.send_raw_email(
           source: extract_email(email.from)
         )
      |> ExAws.request(aws_config)
      |> handle_response()
    rescue
	  (error) 
	    -> {:error, error}
	         |> handle_response()
  end

  defp extract_region(server) do
    case Regex.run(~r/email-smtp\.([a-z0-9-]+)\.amazonaws\.com/, "#{server}") do
      ([_, region]) 
        -> region
      (_) 
         -> raise(ArgumentError,"Invalid AWS SES server: #{inspect(server)}")
    end
  end

  defp extract_email({_name, address}) do
    address
  end
  
  defp extract_email(address) do
    address
  end
  
  defp handle_response({:ok, response}) do
    # Logger.info("SES email sent successfully: #{inspect(response)}")
    {:ok, response}
  end

  defp handle_response({:error, error}) do
    Logger.error("SES email delivery failed: #{inspect(error)}")
    {:error, error}
  end
  
end

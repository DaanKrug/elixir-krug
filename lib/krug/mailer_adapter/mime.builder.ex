defmodule Krug.MimeBuilder do

  @moduledoc false

  def encode(email) do
    {content_type, transfer_encoding, body} = email
                                                |> build_body()
    headers = []  
			    |> add_header("From", format_addresses(email.from))
			    |> add_header("To", format_addresses(email.to))
			    |> add_header("Cc", format_addresses(email.cc))
			    |> add_header("Bcc", format_addresses(email.bcc))
			    |> add_header("Reply-To", get_header(email, "Reply-To"))
			    |> add_header("Subject", encode_header(email.subject))
			    |> add_custom_headers(email.headers)
			    |> add_header("MIME-Version", "1.0")
			    |> add_header("Content-Type", content_type)
			    |> add_header("Content-Transfer-Encoding", transfer_encoding)
    header_data = headers
                    |> Enum.reverse()
                    |> Enum.map(fn({key, value}) -> "#{key}: #{value}" end)
                    |> Enum.join("\r\n")
    header_data <> "\r\n\r\n" <> body
  end

  # --------------------------------------------------
  # Headers
  # --------------------------------------------------

  defp add_header(headers, _key, nil) do
    headers
  end
  
  defp add_header(headers, _key, "") do
    headers
  end
  
  defp add_header(headers, key, value) do
    [{key, safe_header(value)} | headers]
  end

  defp add_custom_headers(headers, custom_headers) do
    custom_headers = cond do
      (custom_headers == nil)
        -> %{}
      true
        -> custom_headers
    end
    Enum.reduce(
      custom_headers, 
      headers, 
      fn({key, value},acc) ->
        cond do
          (String.downcase(to_string(key)) == "reply-to") 
            -> acc
          true
            -> add_header(acc, to_string(key), value)
        end
      end
    )
  end

  defp get_header(email, name) do
    headers = cond do
      (email.headers == nil)
        -> %{}
      true
        -> email.headers
    end
    Enum.find_value(
      headers, 
      fn({key, value}) ->
        if (String.downcase(to_string(key)) == String.downcase(name)) do
          value
        end
      end
    )
  end

  defp safe_header(value) do
    value
      |> to_string()
      |> String.replace(~r/[\r\n]+/, " ")
  end

  # --------------------------------------------------
  # Email addresses
  # --------------------------------------------------

  defp format_addresses(nil) do
    nil
  end
  
  defp format_addresses(addresses) do
    addresses
      |> List.wrap()
      |> Enum.map(&format_address/1)
      |> Enum.join(", ")
  end

  defp format_address({name, address}) do
    name = safe_header(name)
    formatted_name = cond do
      (String.match?(name, ~r/[^\x00-\x7F]/))
        -> name
             |> encode_header()
      true
        -> ~s("#{name |> String.replace("\\", "\\\\") |> String.replace("\"", "\\\"")}")
    end
    "#{formatted_name} <#{safe_header(address)}>"
  end

  defp format_address(address) when is_binary(address) do
    safe_header(address)
  end

  # --------------------------------------------------
  # Header encoding
  # --------------------------------------------------

  defp encode_header(nil) do
    nil
  end
  
  defp encode_header(value) do
    value = safe_header(value)
    cond do
      (String.valid?(value) 
        and String.printable?(value)
          and not String.match?(value, ~r/[^\x00-\x7F]/))
            -> value
      true
        -> "=?UTF-8?B?#{value |> Base.encode64()}?="
    end
  end

  # --------------------------------------------------
  # MIME body
  # --------------------------------------------------

  defp build_body(email) do
    text = email.text_body
    html = email.html_body
    cond do
      (text != nil and html != nil) 
        -> build_body_text_and_html(text,html)
      (html != nil) 
        -> {"text/html; charset=UTF-8","base64",encode_body(html)}
      (text != nil) 
        -> {"text/plain; charset=UTF-8","base64",encode_body(text)}
      true 
        -> {"text/plain; charset=UTF-8","base64",""}
    end
  end
  
  defp build_body_text_and_html(text,html) do
    boundary = boundary()
    body = [
      "--#{boundary}",
      "Content-Type: text/plain; charset=UTF-8",
      "Content-Transfer-Encoding: base64",
      "",
      encode_body(text),
      "--#{boundary}",
      "Content-Type: text/html; charset=UTF-8",
      "Content-Transfer-Encoding: base64",
      "",
      encode_body(html),
      "--#{boundary}--",
      ""
    ]
      |> Enum.join("\r\n")
    {"multipart/alternative; boundary=\"#{boundary}\"", nil, body}
  end

  defp encode_body(body) do
    body
      |> to_string()
      |> Base.encode64()
      |> String.graphemes()
      |> Enum.chunk_every(76)
      |> Enum.map_join("\r\n", &Enum.join/1)
  end

  defp boundary() do
    "----KrugMimeBoundary" <> (:crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower))
  end
  
end




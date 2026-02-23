module RequestSpecHelpers
  def sign_in(user)
    post '/api/v1/login', params: { email: user.email, password: 'Password1' }
  end

  def json_response
    JSON.parse(response.body)
  end
end

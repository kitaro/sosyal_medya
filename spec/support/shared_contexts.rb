RSpec.shared_context 'authenticated user' do
  let(:user) { create(:user) }
  before { sign_in(user) }
end

RSpec.shared_context 'authenticated admin' do
  let(:admin) { create(:user, :admin) }
  before { sign_in(admin) }
end

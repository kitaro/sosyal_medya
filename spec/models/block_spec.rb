require 'rails_helper'

RSpec.describe Block, type: :model do
  describe 'associations' do
    it { is_expected.to belong_to(:blocker).class_name('User') }
    it { is_expected.to belong_to(:blocked).class_name('User') }
  end

  describe 'validations' do
    subject { build(:block) }

    it { is_expected.to validate_uniqueness_of(:blocker_id).scoped_to(:blocked_id) }

    it 'cannot block self' do
      user = create(:user)
      block = build(:block, blocker: user, blocked: user)
      expect(block).not_to be_valid
      expect(block.errors[:blocked_id]).to be_present
    end
  end
end

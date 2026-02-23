require 'rails_helper'

RSpec.describe BlockService do
  describe '.block' do
    let(:blocker) { create(:user) }
    let(:blocked) { create(:user) }

    it 'creates a block record' do
      expect {
        BlockService.block(blocker: blocker, blocked: blocked)
      }.to change(Block, :count).by(1)
    end

    it 'returns success result' do
      result = BlockService.block(blocker: blocker, blocked: blocked)
      expect(result.success?).to be true
    end

    it 'removes mutual followships' do
      create(:followship, follower: blocker, followed: blocked, status: 'accepted')
      create(:followship, follower: blocked, followed: blocker, status: 'accepted')

      BlockService.block(blocker: blocker, blocked: blocked)

      expect(Followship.where(follower: blocker, followed: blocked)).to be_empty
      expect(Followship.where(follower: blocked, followed: blocker)).to be_empty
    end

    it 'invalidates cache for both users' do
      expect(blocker).to receive(:invalidate_blocked_ids_cache!)
      expect(blocked).to receive(:invalidate_blocked_ids_cache!)
      BlockService.block(blocker: blocker, blocked: blocked)
    end

    it 'returns error when blocking self' do
      result = BlockService.block(blocker: blocker, blocked: blocker)
      expect(result.success?).to be false
      expect(result.error).to eq('Cannot block yourself')
    end

    it 'returns error on duplicate block' do
      BlockService.block(blocker: blocker, blocked: blocked)
      result = BlockService.block(blocker: blocker, blocked: blocked)
      expect(result.success?).to be false
    end
  end

  describe '.unblock' do
    let(:blocker) { create(:user) }
    let(:blocked) { create(:user) }

    before { create(:block, blocker: blocker, blocked: blocked) }

    it 'destroys the block record' do
      expect {
        BlockService.unblock(blocker: blocker, blocked: blocked)
      }.to change(Block, :count).by(-1)
    end

    it 'returns success result' do
      result = BlockService.unblock(blocker: blocker, blocked: blocked)
      expect(result.success?).to be true
    end

    it 'returns error when block not found' do
      other = create(:user)
      result = BlockService.unblock(blocker: blocker, blocked: other)
      expect(result.success?).to be false
      expect(result.error).to eq('Block not found')
    end
  end
end

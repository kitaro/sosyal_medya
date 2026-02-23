require 'rails_helper'

RSpec.describe NotificationService do
  describe '.notify' do
    let(:recipient) { create(:user) }
    let(:actor) { create(:user) }
    let(:post) { create(:post, user: recipient) }

    it 'creates a notification' do
      expect {
        NotificationService.notify(recipient: recipient, actor: actor, notifiable: post, type: 'like')
      }.to change(Notification, :count).by(1)
    end

    it 'sets correct notification attributes' do
      NotificationService.notify(recipient: recipient, actor: actor, notifiable: post, type: 'like')
      notification = Notification.last
      expect(notification.recipient).to eq(recipient)
      expect(notification.actor).to eq(actor)
      expect(notification.notification_type).to eq('like')
    end

    it 'skips when recipient is the actor (self-notification)' do
      expect {
        NotificationService.notify(recipient: actor, actor: actor, notifiable: post, type: 'like')
      }.not_to change(Notification, :count)
    end

    it 'skips when there is a block between users' do
      create(:block, blocker: recipient, blocked: actor)
      expect {
        NotificationService.notify(recipient: recipient, actor: actor, notifiable: post, type: 'like')
      }.not_to change(Notification, :count)
    end

    it 'skips when actor is blocked by recipient' do
      create(:block, blocker: actor, blocked: recipient)
      expect {
        NotificationService.notify(recipient: recipient, actor: actor, notifiable: post, type: 'like')
      }.not_to change(Notification, :count)
    end
  end

  describe '.notify_reposters' do
    let(:post_owner) { create(:user) }
    let(:post) { create(:post, user: post_owner) }
    let(:reposter1) { create(:user) }
    let(:reposter2) { create(:user) }

    before do
      create(:repost, user: reposter1, original_post: post)
      create(:repost, user: reposter2, original_post: post)
    end

    it 'notifies all reposters except the actor' do
      expect {
        NotificationService.notify_reposters(post: post, actor: post_owner, type: 'post_edited')
      }.to change(Notification, :count).by(2)
    end

    it 'excludes the actor from notifications' do
      create(:repost, user: post_owner, original_post: create(:post))
      # post_owner is both actor and potentially a reposter
      NotificationService.notify_reposters(post: post, actor: reposter1, type: 'post_edited')
      expect(Notification.where(recipient: reposter1)).to be_empty
    end
  end

  describe '.notify_mentions' do
    let(:actor) { create(:user) }
    let!(:mentioned_user) { create(:user, username: 'johndoe') }
    let(:post) { create(:post, user: actor) }

    it 'creates notification for mentioned user' do
      expect {
        NotificationService.notify_mentions(text: 'Hello @johndoe!', actor: actor, notifiable: post)
      }.to change(Notification, :count).by(1)
    end

    it 'does not notify the actor even if mentioned' do
      expect {
        NotificationService.notify_mentions(text: "Hello @#{actor.username}!", actor: actor, notifiable: post)
      }.not_to change(Notification, :count)
    end

    it 'does not notify non-existent users' do
      expect {
        NotificationService.notify_mentions(text: 'Hello @nonexistentuser!', actor: actor, notifiable: post)
      }.not_to change(Notification, :count)
    end

    it 'skips blank text' do
      expect {
        NotificationService.notify_mentions(text: '', actor: actor, notifiable: post)
      }.not_to change(Notification, :count)
    end

    it 'respects allow_tagging preference' do
      mentioned_user.preference.update!(allow_tagging: false)
      expect {
        NotificationService.notify_mentions(text: 'Hello @johndoe!', actor: actor, notifiable: post)
      }.not_to change(Notification, :count)
    end
  end
end

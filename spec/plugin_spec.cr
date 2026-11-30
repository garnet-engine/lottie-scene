require "spec"
require "../src/garnet-lottie-scene"

describe Garnet::Lottie::Scene::Plugin do
  it "plays every Composition, republishes changed drawings and emits markers" do
    doc = Garnet::Lottie::Document.parse(File.read(["#{__DIR__}/../lib/garnet-lottie/spec/fixtures/translation.json", "#{__DIR__}/../../lottie/spec/fixtures/translation.json"].find { |path| File.exists?(path) } || "#{__DIR__}/../../lottie/spec/fixtures/translation.json"))
    world = Garnet::World.new
    world.add_plugin(Garnet::Lottie::Scene::Plugin.new)
    track = Garnet::Animation::EventTrack.new([Garnet::Animation::Marker.new(0.25.seconds, "beat")])
    playing = world.spawn(Garnet::Lottie::Scene::Composition.new(doc.instantiate(:loop), track))
    held_player = doc.instantiate(:loop)
    held_player.pause
    held = world.spawn(Garnet::Lottie::Scene::Composition.new(held_player))
    held_picture = held[Garnet::Graphics::Components::Picture].drawing
    markers = [] of String
    world.schedule.add(:render, name: "test.markers") do |w, _|
      w.events(Garnet::Lottie::Scene::MarkerReached) { |event| markers << event.name }
    end
    world.schedule.systems.map(&.name).should contain("lottie.animate")
    world.frame(0.5_f32)
    markers.should eq(["beat"])
    playing[Garnet::Lottie::Scene::Composition].player.time.should eq(0.5.seconds)
    playing[Garnet::Graphics::Components::Picture].drawing[0].as(Garnet::Graphics::PictureOp).transform[0, 3].should be_close(16, 0.001)
    held[Garnet::Graphics::Components::Picture].drawing.should be(held_picture)
  end
end
